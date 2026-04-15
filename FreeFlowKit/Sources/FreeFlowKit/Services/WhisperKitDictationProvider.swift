import AVFoundation
import Foundation
import WhisperKit

/// Dictation provider that runs Whisper locally via WhisperKit.
///
/// Decodes the incoming WAV to Float32 PCM at 16 kHz and hands it to a
/// cached `WhisperKit` instance for on-device transcription. The raw
/// transcript is then run through the existing `PolishPipeline` to
/// match the shape of the OpenAI path.
///
/// The model is lazily loaded on the first `dictate` call and reused
/// for subsequent calls. WhisperKit downloads the model on first use
/// and caches it under `~/Library/Application Support`.
public final class WhisperKitDictationProvider: DictationProviding, @unchecked Sendable {

    /// Default model. `large-v3-turbo` balances accuracy and latency on
    /// Apple Silicon; override via `init(modelName:)` to try others
    /// (e.g. `distil-large-v3`, `base`, `small`).
    public static let defaultModel = "openai_whisper-large-v3-v20240930_turbo"

    private let modelName: String
    private let polishChatClient: (any PolishChatClient)?
    private let polishModel: String

    /// Language code for polish prompt selection and Whisper decoding
    /// (e.g. "en", "fr"). `nil` lets WhisperKit auto-detect.
    public var language: String?

    private let pipeLock = NSLock()
    private var cached: WhisperKit?
    private var loadingTask: Task<WhisperKit, Error>?

    public init(
        modelName: String = WhisperKitDictationProvider.defaultModel,
        polishChatClient: (any PolishChatClient)? = nil,
        polishModel: String = PolishPipeline.polishModel,
        language: String? = nil
    ) {
        self.modelName = modelName
        self.polishChatClient = polishChatClient
        self.polishModel = polishModel
        self.language = language
    }

    // MARK: - DictationProviding

    public func dictate(audio: Data, context: AppContext) async throws -> String {
        guard !audio.isEmpty else {
            throw DictationError.emptyAudio
        }

        let samples: [Float]
        do {
            samples = try Self.decodeWAVToFloat32Mono16k(audio)
        } catch {
            throw DictationError.invalidResponse
        }

        let kit = try await loadWhisperKit()
        try Task.checkCancellation()

        let options = DecodingOptions(
            verbose: false,
            task: .transcribe,
            language: language,
            temperatureFallbackCount: 3,
            usePrefillPrompt: true,
            skipSpecialTokens: true,
            withoutTimestamps: true
        )

        let results: [TranscriptionResult]
        do {
            results = try await kit.transcribe(audioArray: samples, decodeOptions: options)
        } catch {
            throw DictationError.networkError(error.localizedDescription)
        }

        let raw = results.map { $0.text }.joined(separator: " ")
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            return ""
        }

        return await polish(trimmed, context: context)
    }

    // MARK: - Model loading

    private func loadWhisperKit() async throws -> WhisperKit {
        pipeLock.lock()
        if let cached {
            pipeLock.unlock()
            return cached
        }
        if let existing = loadingTask {
            pipeLock.unlock()
            return try await existing.value
        }
        let modelName = self.modelName
        let task = Task { () throws -> WhisperKit in
            let config = WhisperKitConfig(model: modelName, verbose: false, prewarm: true, load: true)
            return try await WhisperKit(config)
        }
        loadingTask = task
        pipeLock.unlock()

        do {
            let kit = try await task.value
            pipeLock.lock()
            cached = kit
            loadingTask = nil
            pipeLock.unlock()
            return kit
        } catch {
            pipeLock.lock()
            loadingTask = nil
            pipeLock.unlock()
            throw error
        }
    }

    // MARK: - Polishing (mirrors OpenAIDictationProvider)

    private func polish(_ raw: String, context: AppContext) async -> String {
        let substituted = PolishPipeline.substituteDictatedPunctuation(raw)
        let stripped = PolishPipeline.stripKeepTags(substituted)

        if PolishPipeline.isClean(stripped) {
            return stripped
        }

        guard let polishChatClient else {
            return PolishPipeline.normalizeFormatting(stripped)
        }

        let userPrompt = PolishPipeline.buildUserPrompt(
            substituted, context: context, language: language)
        do {
            let polished = try await polishChatClient.complete(
                model: polishModel,
                systemPrompt: PolishPipeline.systemPrompt(forLanguage: language),
                userPrompt: userPrompt)
            if polished.isEmpty {
                return PolishPipeline.normalizeFormatting(stripped)
            }
            return PolishPipeline.normalizeFormatting(
                PolishPipeline.stripKeepTags(polished))
        } catch {
            return PolishPipeline.normalizeFormatting(stripped)
        }
    }

    // MARK: - WAV decoding

    /// Decode a WAV blob (RIFF + PCM) to a Float32 mono buffer at 16 kHz,
    /// which is WhisperKit's required input format. Supports the formats
    /// the app's WAVEncoder produces plus typical 44.1/48 kHz inputs.
    static func decodeWAVToFloat32Mono16k(_ wav: Data) throws -> [Float] {
        let tmp = FileManager.default.temporaryDirectory
            .appendingPathComponent("freeflow-whisper-\(UUID().uuidString).wav")
        try wav.write(to: tmp)
        defer { try? FileManager.default.removeItem(at: tmp) }

        let file = try AVAudioFile(forReading: tmp)
        let sourceFormat = file.processingFormat

        guard
            let targetFormat = AVAudioFormat(
                commonFormat: .pcmFormatFloat32,
                sampleRate: 16_000,
                channels: 1,
                interleaved: false
            ),
            let converter = AVAudioConverter(from: sourceFormat, to: targetFormat)
        else {
            throw DictationError.invalidResponse
        }

        let frameCount = AVAudioFrameCount(file.length)
        guard
            let inputBuffer = AVAudioPCMBuffer(
                pcmFormat: sourceFormat, frameCapacity: frameCount)
        else {
            throw DictationError.invalidResponse
        }
        try file.read(into: inputBuffer)

        let ratio = 16_000.0 / sourceFormat.sampleRate
        let outCapacity = AVAudioFrameCount(Double(inputBuffer.frameLength) * ratio + 1024)
        guard
            let outputBuffer = AVAudioPCMBuffer(
                pcmFormat: targetFormat, frameCapacity: outCapacity)
        else {
            throw DictationError.invalidResponse
        }

        var consumed = false
        var convError: NSError?
        let status = converter.convert(to: outputBuffer, error: &convError) { _, inputStatus in
            if consumed {
                inputStatus.pointee = .endOfStream
                return nil
            }
            consumed = true
            inputStatus.pointee = .haveData
            return inputBuffer
        }

        if status == .error || convError != nil {
            throw DictationError.invalidResponse
        }

        guard let channelData = outputBuffer.floatChannelData else {
            throw DictationError.invalidResponse
        }
        let length = Int(outputBuffer.frameLength)
        return Array(UnsafeBufferPointer(start: channelData[0], count: length))
    }
}
