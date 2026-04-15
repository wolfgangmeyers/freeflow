import Foundation
import Testing

@testable import FreeFlowKit

@Suite("WhisperKitDictationProvider")
struct WhisperKitDictationProviderTests {

    @Test("empty audio throws emptyAudio")
    func emptyAudioThrows() async {
        let provider = WhisperKitDictationProvider(polishChatClient: nil)
        do {
            _ = try await provider.dictate(audio: Data(), context: AppContext.empty)
            Issue.record("expected emptyAudio throw")
        } catch let error as DictationError {
            #expect(error == .emptyAudio)
        } catch {
            Issue.record("unexpected error: \(error)")
        }
    }

    @Test("WAV decoder produces 16 kHz mono float samples")
    func decodesToFloat32Mono16k() throws {
        let samples = makeSineWAV(
            frequency: 440, sampleRate: 16_000, durationSeconds: 0.5)
        let floats = try WhisperKitDictationProvider.decodeWAVToFloat32Mono16k(samples)
        // 0.5s × 16 kHz = 8000 samples. Allow a tiny fudge for converter padding.
        #expect(floats.count >= 7900 && floats.count <= 8200)
        // Sine should produce values in [-1, 1] with some non-zero energy.
        let peak = floats.map { abs($0) }.max() ?? 0
        #expect(peak > 0.1)
    }

    @Test("WAV decoder resamples 44.1 kHz input down to 16 kHz")
    func resamples441To16k() throws {
        let wav = makeSineWAV(
            frequency: 440, sampleRate: 44_100, durationSeconds: 0.5)
        let floats = try WhisperKitDictationProvider.decodeWAVToFloat32Mono16k(wav)
        // 0.5s × 16 kHz target = 8000 samples.
        #expect(floats.count >= 7800 && floats.count <= 8400)
    }

    @Test(
        "end-to-end transcribes a spoken clip when the model is available",
        .enabled(if: ProcessInfo.processInfo.environment["FREEFLOW_TEST_WHISPERKIT"] == "1")
    )
    func endToEnd() async throws {
        // Requires a WAV at $FREEFLOW_TEST_WHISPERKIT_WAV (16-bit mono PCM
        // preferred). Downloads the Whisper model on first run.
        guard
            let path = ProcessInfo.processInfo
                .environment["FREEFLOW_TEST_WHISPERKIT_WAV"]
        else {
            Issue.record("set FREEFLOW_TEST_WHISPERKIT_WAV to a speech WAV path")
            return
        }
        let data = try Data(contentsOf: URL(fileURLWithPath: path))
        let provider = WhisperKitDictationProvider(polishChatClient: nil, language: "en")
        let text = try await provider.dictate(audio: data, context: AppContext.empty)
        #expect(!text.isEmpty)
    }
}

// MARK: - Helpers

/// Build a minimal 16-bit PCM mono WAV at `sampleRate` with a sine tone.
private func makeSineWAV(
    frequency: Double, sampleRate: Int, durationSeconds: Double
) -> Data {
    let frameCount = Int(Double(sampleRate) * durationSeconds)
    var pcm = Data()
    pcm.reserveCapacity(frameCount * 2)
    for i in 0..<frameCount {
        let t = Double(i) / Double(sampleRate)
        let sample = Int16(sin(2.0 * .pi * frequency * t) * 20_000)
        var le = sample.littleEndian
        withUnsafeBytes(of: &le) { pcm.append(contentsOf: $0) }
    }

    var wav = Data()
    let byteRate = sampleRate * 2
    func u32(_ v: UInt32) -> Data {
        var le = v.littleEndian
        return Data(bytes: &le, count: 4)
    }
    func u16(_ v: UInt16) -> Data {
        var le = v.littleEndian
        return Data(bytes: &le, count: 2)
    }

    wav.append("RIFF".data(using: .ascii)!)
    wav.append(u32(UInt32(36 + pcm.count)))
    wav.append("WAVE".data(using: .ascii)!)
    wav.append("fmt ".data(using: .ascii)!)
    wav.append(u32(16))          // chunk size
    wav.append(u16(1))           // PCM format
    wav.append(u16(1))           // channels
    wav.append(u32(UInt32(sampleRate)))
    wav.append(u32(UInt32(byteRate)))
    wav.append(u16(2))           // block align
    wav.append(u16(16))          // bits per sample
    wav.append("data".data(using: .ascii)!)
    wav.append(u32(UInt32(pcm.count)))
    wav.append(pcm)
    return wav
}
