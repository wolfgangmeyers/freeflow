import Foundation
import Testing

@testable import FreeFlowKit

@Suite("DictationMode")
struct DictationModeTests {

    @Test("Cloud mode requires an OpenAI API key")
    func cloudRequiresKey() {
        #expect(DictationMode.cloud.requiresOpenAIKey == true)
        #expect(DictationMode.cloud.isOnDevice == false)
    }

    @Test("On-device Apple mode does not require an OpenAI key")
    func localDoesNotRequireKey() {
        #expect(DictationMode.local.requiresOpenAIKey == false)
        #expect(DictationMode.local.isOnDevice == true)
    }

    @Test("Local Whisper mode does not require an OpenAI key")
    func localWhisperDoesNotRequireKey() {
        // Regression guard: selecting Local Whisper must not trigger the
        // OpenAI API-key prompt. Transcription runs on-device via
        // WhisperKit, so the cloud key is irrelevant.
        #expect(DictationMode.localWhisper.requiresOpenAIKey == false)
        #expect(DictationMode.localWhisper.isOnDevice == true)
    }

    @Test("Only cloud mode requires a key")
    func exactlyCloudRequiresKey() {
        let requiring = DictationMode.allCases.filter { $0.requiresOpenAIKey }
        #expect(requiring == [.cloud])
    }
}
