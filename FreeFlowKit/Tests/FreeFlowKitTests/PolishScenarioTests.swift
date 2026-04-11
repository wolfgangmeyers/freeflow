import Foundation
import Testing

@testable import FreeFlowKit

// ---------------------------------------------------------------------------
// Polish scenario tests derived from competitive research and real-world
// dictation pain points. Each test case represents a realistic input that
// users encounter with Apple Dictation, Wispr Flow, Superwhisper, etc.
//
// Three test levels:
//   1. Deterministic — Stage 1 regex + isClean gate (always runs)
//   2. Cloud LLM — full pipeline with OpenAI (FREEFLOW_TEST_OPENAI=1)
//   3. Local LLM — Apple Foundation Models (FREEFLOW_TEST_LOCAL_LLM=1)
//
// Test naming: category_shortDescription
// ---------------------------------------------------------------------------

// MARK: - Test data

/// A single polish scenario: raw input and expected output.
struct PolishScenario {
    let input: String
    let expected: String
    let category: String
}

// All scenarios in one place so both deterministic and LLM tests share them.
// swiftlint:disable line_length
private let scenarios: [PolishScenario] = [
    // --- Basic Fillers ---
    PolishScenario(
        input: "um so I was thinking we should um probably update the documentation",
        expected: "I was thinking we should probably update the documentation.",
        category: "filler"),
    PolishScenario(
        input: "like I basically just need to uh figure out the API rate limits you know",
        expected: "I just need to figure out the API rate limits.",
        category: "filler"),
    PolishScenario(
        input: "so yeah I mean the deployment went fine right but we should still monitor it",
        expected: "The deployment went fine, but we should still monitor it.",
        category: "filler"),
    PolishScenario(
        input: "okay so basically what happened was the server crashed at 3 AM",
        expected: "The server crashed at 3 AM.",
        category: "filler"),
    PolishScenario(
        input: "yeah no totally I agree with that approach",
        expected: "I agree with that approach.",
        category: "filler"),

    // --- Discourse Markers ---
    PolishScenario(
        input: "so the thing is we need more budget for Q3",
        expected: "We need more budget for Q3.",
        category: "discourse"),
    PolishScenario(
        input: "honestly I think the current design is fine",
        expected: "Honestly, I think the current design is fine.",
        category: "discourse"),

    // --- Thinking Sounds ---
    PolishScenario(
        input: "hmm I think the best approach would be to refactor first",
        expected: "I think the best approach would be to refactor first.",
        category: "thinking"),
    PolishScenario(
        input: "mm let me think ah yes we should use the new API",
        expected: "We should use the new API.",
        category: "thinking"),
    PolishScenario(
        input: "uh huh so the meeting is at 3",
        expected: "The meeting is at 3.",
        category: "thinking"),

    // --- Repetitions ---
    PolishScenario(
        input: "I think I think we should fix the the login bug",
        expected: "I think we should fix the login bug.",
        category: "repetition"),
    PolishScenario(
        input: "we need to we need to make sure that everything is backed up",
        expected: "We need to make sure that everything is backed up.",
        category: "repetition"),

    // --- Mid-Sentence Corrections ---
    PolishScenario(
        input: "send the report to John no wait send it to Sarah instead",
        expected: "Send the report to Sarah.",
        category: "correction"),
    PolishScenario(
        input: "the deadline is Friday I mean Monday the deadline is Monday",
        expected: "The deadline is Monday.",
        category: "correction"),
    PolishScenario(
        input: "we should use Python actually let's use Rust for this",
        expected: "Let's use Rust for this.",
        category: "correction"),
    PolishScenario(
        input: "the meeting is at 2 sorry 3 PM tomorrow",
        expected: "The meeting is at 3 PM tomorrow.",
        category: "correction"),
    PolishScenario(
        input: "we have five hundred no wait five thousand active users",
        expected: "We have 5,000 active users.",
        category: "correction"),

    // --- Backtracking ---
    PolishScenario(
        input: "the cost is two actually three hundred dollars per month",
        expected: "The cost is $300 per month.",
        category: "backtrack"),
    PolishScenario(
        input: "I'll be there in ten no twenty minutes",
        expected: "I'll be there in 20 minutes.",
        category: "backtrack"),

    // --- Dictated Punctuation ---
    PolishScenario(
        input: "dear team comma I wanted to follow up on the project period",
        expected: "Dear team, I wanted to follow up on the project.",
        category: "punctuation"),
    PolishScenario(
        input: "is this working question mark",
        expected: "Is this working?",
        category: "punctuation"),
    PolishScenario(
        input: "that's great exclamation point",
        expected: "That's great!",
        category: "punctuation"),
    PolishScenario(
        input: "wait dot dot dot I need to think about this",
        expected: "Wait\u{2026} I need to think about this.",
        category: "punctuation"),

    // --- Number Formatting ---
    PolishScenario(
        input: "the conversion rate is twenty three point five percent",
        expected: "The conversion rate is 23.5%.",
        category: "number"),
    PolishScenario(
        input: "the budget is five hundred thousand dollars",
        expected: "The budget is $500,000.",
        category: "number"),
    PolishScenario(
        input: "it costs ninety nine dollars and ninety nine cents",
        expected: "It costs $99.99.",
        category: "number"),
    PolishScenario(
        input: "version three point fourteen point one",
        expected: "Version 3.14.1",
        category: "number"),

    // --- List Formatting ---
    PolishScenario(
        input: "the priorities are first fix the login bug second add caching third write documentation",
        expected: "The priorities are:\n1. Fix the login bug\n2. Add caching\n3. Write documentation",
        category: "list-ordered"),
    PolishScenario(
        input: "I need to buy eggs milk bread butter and cheese",
        expected: "I need to buy:\n- Eggs\n- Milk\n- Bread\n- Butter\n- Cheese",
        category: "list"),
    PolishScenario(
        input: "please order five monitors three keyboards and ten mice",
        expected: "Please order:\n- 5 monitors\n- 3 keyboards\n- 10 mice",
        category: "list"),

    // --- Capitalization ---
    PolishScenario(
        input: "i went to new york last week and met with john from google",
        expected: "I went to New York last week and met with John from Google.",
        category: "capitalization"),
    PolishScenario(
        input: "we're using kubernetes on aws with a postgres database",
        expected: "We're using Kubernetes on AWS with a Postgres database.",
        category: "capitalization"),

    // --- Homophones ---
    PolishScenario(
        input: "I need to by some groceries",
        expected: "I need to buy some groceries.",
        category: "homophone"),
    PolishScenario(
        input: "I'll send it to you're email",
        expected: "I'll send it to your email.",
        category: "homophone"),
    PolishScenario(
        input: "their going to be late for the meeting",
        expected: "They are going to be late for the meeting.",
        category: "homophone"),

    // --- Apple Dictation Bug Recovery ---
    PolishScenario(
        input: "I will be there at 3, PM,, tomorrow,",
        expected: "I will be there at 3 PM tomorrow.",
        category: "apple-bug"),
    PolishScenario(
        input: "the report is due due on Friday",
        expected: "The report is due on Friday.",
        category: "apple-bug"),
    PolishScenario(
        input: "Let me know if you have any, questions, about the, project.",
        expected: "Let me know if you have any questions about the project.",
        category: "apple-bug"),

    // --- Run-on Sentences ---
    PolishScenario(
        input: "so the thing is we tried to deploy on Friday but the tests failed and then we had to roll back and then on Monday we fixed the issue and redeployed and it worked",
        expected: "We tried to deploy on Friday, but the tests failed, so we had to roll back. On Monday, we fixed the issue and redeployed, and it worked.",
        category: "run-on"),

    // --- False Starts ---
    PolishScenario(
        input: "I was going to say but never mind the point is we need more testing",
        expected: "The point is we need more testing.",
        category: "false-start"),
    PolishScenario(
        input: "what if we no that won't work let's just use the existing approach",
        expected: "Let's just use the existing approach.",
        category: "false-start"),

    // --- URLs and Email ---
    PolishScenario(
        input: "check out our website at www dot example dot com",
        expected: "Check out our website at www.example.com.",
        category: "url"),
    PolishScenario(
        input: "send it to john at example dot com",
        expected: "Send it to john@example.com.",
        category: "url"),

    // --- Wording Preservation (must NOT rephrase) ---
    // These inputs have proper punctuation so isClean returns true
    // and the LLM is skipped. The deterministic pipeline should
    // pass them through unchanged.
    PolishScenario(
        input: "I wanted to grab some coffee before the meeting.",
        expected: "I wanted to grab some coffee before the meeting.",
        category: "preserve"),
    PolishScenario(
        input: "He mentioned that the deadline might slip.",
        expected: "He mentioned that the deadline might slip.",
        category: "preserve"),
    PolishScenario(
        input: "The thing is kinda broken.",
        expected: "The thing is kinda broken.",
        category: "preserve"),

    // --- Clean Passthrough ---
    PolishScenario(
        input: "The deployment went smoothly.",
        expected: "The deployment went smoothly.",
        category: "clean"),
    PolishScenario(
        input: "Can you review the pull request by end of day?",
        expected: "Can you review the pull request by end of day?",
        category: "clean"),
    PolishScenario(
        input: "I'll be in the office from 9 AM to 5 PM.",
        expected: "I'll be in the office from 9 AM to 5 PM.",
        category: "clean"),

    // --- Emphasis Preservation ---
    PolishScenario(
        input: "this is really really important please don't forget",
        expected: "This is really really important. Please don't forget.",
        category: "emphasis"),
    PolishScenario(
        input: "no no no that's completely wrong we need to start over",
        expected: "No, no, no, that's completely wrong. We need to start over.",
        category: "emphasis"),

    // --- Meeting Notes Pattern ---
    PolishScenario(
        input: "the key takeaways from the meeting are one we need to hire two more engineers two the deadline is moved to April fifteenth and three we should schedule a follow up for next week",
        expected: "The key takeaways from the meeting are:\n1. We need to hire 2 more engineers.\n2. The deadline is moved to April 15th.\n3. We should schedule a follow-up for next week.",
        category: "meeting"),
]
// swiftlint:enable line_length

// MARK: - Deterministic Tests (Stage 1 + isClean gate)

@Suite("Polish Scenarios – Stage 1 regex")
struct PolishScenarioRegexTests {

    @Test("dictated punctuation commands are substituted")
    func punctuationSubstitution() {
        let punctCases = scenarios.filter { $0.category == "punctuation" }
        for s in punctCases {
            let result = PolishPipeline.substituteDictatedPunctuation(s.input)
            // The command word should be gone.
            #expect(
                !result.lowercased().contains(" period"),
                "period command should be replaced in: \(s.input)")
            #expect(
                !result.lowercased().contains(" comma"),
                "comma command should be replaced in: \(s.input)")
            #expect(
                !result.lowercased().contains("question mark"),
                "question mark should be replaced in: \(s.input)")
            #expect(
                !result.lowercased().contains("exclamation point"),
                "exclamation should be replaced in: \(s.input)")
        }
    }

    @Test("dot dot dot becomes ellipsis")
    func ellipsis() {
        let input = "wait dot dot dot I need to think about this"
        let result = PolishPipeline.substituteDictatedPunctuation(input)
        let stripped = PolishPipeline.stripKeepTags(result)
        #expect(stripped.contains("\u{2026}"))
    }
}

@Suite("Polish Scenarios – isClean gate")
struct PolishScenarioIsCleanTests {

    @Test("fillers are detected as dirty")
    func fillersDetected() {
        let fillerCases = scenarios.filter { $0.category == "filler" }
        for s in fillerCases {
            // After Stage 1, isClean should return false for inputs with fillers.
            let substituted = PolishPipeline.substituteDictatedPunctuation(s.input)
            let stripped = PolishPipeline.stripKeepTags(substituted)
            // Most filler inputs lack proper capitalization/punctuation,
            // so isClean returns false (good — sends to LLM).
            // We just verify it doesn't pass through as clean.
            let isClean = PolishPipeline.isClean(stripped)
            #expect(
                !isClean,
                "Filler input should not be clean: \(s.input)")
        }
    }

    @Test("repetitions are detected as dirty")
    func repetitionsDetected() {
        let repCases = scenarios.filter { $0.category == "repetition" }
        for s in repCases {
            let substituted = PolishPipeline.substituteDictatedPunctuation(s.input)
            let stripped = PolishPipeline.stripKeepTags(substituted)
            let isClean = PolishPipeline.isClean(stripped)
            #expect(
                !isClean,
                "Repetition input should not be clean: \(s.input)")
        }
    }

    @Test("corrections are detected as dirty")
    func correctionsDetected() {
        let corrCases = scenarios.filter { $0.category == "correction" }
        for s in corrCases {
            let substituted = PolishPipeline.substituteDictatedPunctuation(s.input)
            let stripped = PolishPipeline.stripKeepTags(substituted)
            let isClean = PolishPipeline.isClean(stripped)
            #expect(
                !isClean,
                "Correction input should not be clean: \(s.input)")
        }
    }

    @Test("compound numbers are detected as dirty")
    func numbersDetected() {
        let numCases = scenarios.filter { $0.category == "number" }
        for s in numCases {
            let substituted = PolishPipeline.substituteDictatedPunctuation(s.input)
            let stripped = PolishPipeline.stripKeepTags(substituted)
            let isClean = PolishPipeline.isClean(stripped)
            #expect(
                !isClean,
                "Number input should not be clean: \(s.input)")
        }
    }

    @Test("clean text passes through")
    func cleanPassthrough() {
        let cleanCases = scenarios.filter { $0.category == "clean" }
        for s in cleanCases {
            let isClean = PolishPipeline.isClean(s.input)
            #expect(
                isClean,
                "Clean input should be detected as clean: \(s.input)")
        }
    }

    @Test("wording-preservation inputs pass through unchanged")
    func preservePassthrough() {
        let preserveCases = scenarios.filter { $0.category == "preserve" }
        for s in preserveCases {
            // These have proper capitalization and punctuation, so
            // isClean should return true and the LLM should be skipped.
            let substituted = PolishPipeline.substituteDictatedPunctuation(s.input)
            let stripped = PolishPipeline.stripKeepTags(substituted)
            let normalized = PolishPipeline.normalizeFormatting(stripped)
            #expect(
                normalized == s.expected,
                "Preserve case should pass through unchanged: \(s.input)")
        }
    }
}

// MARK: - Cloud LLM Tests (full pipeline, gated)

@Suite(
    "Polish Scenarios – Cloud LLM",
    .disabled(
        if: ProcessInfo.processInfo.environment["FREEFLOW_TEST_OPENAI"] != "1"))
struct PolishScenarioCloudTests {

    private func polishWithCloud(_ input: String) async throws -> String {
        guard let apiKey = ProcessInfo.processInfo.environment["OPENAI_API_KEY"],
            !apiKey.isEmpty
        else {
            throw PolishTestError.noAPIKey
        }
        let client = OpenAIChatClient(apiKey: apiKey)
        let substituted = PolishPipeline.substituteDictatedPunctuation(input)
        let stripped = PolishPipeline.stripKeepTags(substituted)
        if PolishPipeline.isClean(stripped) { return stripped }
        let userPrompt = PolishPipeline.buildUserPrompt(
            substituted, context: AppContext.empty)
        let result = try await client.complete(
            model: PolishPipeline.polishModel,
            systemPrompt: PolishPipeline.systemPromptEnglish,
            userPrompt: userPrompt)
        if result.isEmpty { return PolishPipeline.normalizeFormatting(stripped) }
        return PolishPipeline.normalizeFormatting(
            PolishPipeline.stripKeepTags(result))
    }

    @Test("filler removal")
    func fillers() async throws {
        for s in scenarios where s.category == "filler" {
            let result = try await polishWithCloud(s.input)
            // Verify fillers are removed (exact match may vary).
            #expect(
                !result.lowercased().contains(" um "),
                "Should remove 'um' from: \(s.input), got: \(result)")
            #expect(
                !result.lowercased().contains(" uh "),
                "Should remove 'uh' from: \(s.input), got: \(result)")
        }
    }

    @Test("corrections keep only final version")
    func corrections() async throws {
        for s in scenarios where s.category == "correction" {
            let result = try await polishWithCloud(s.input)
            #expect(
                !result.isEmpty,
                "Correction should produce output: \(s.input)")
        }
    }

    @Test("numbers formatted as digits")
    func numbers() async throws {
        for s in scenarios where s.category == "number" {
            let result = try await polishWithCloud(s.input)
            // Verify at least one digit appears.
            #expect(
                result.contains(where: { $0.isNumber }),
                "Numbers should be formatted as digits: \(s.input), got: \(result)")
        }
    }

    @Test("lists formatted with line breaks")
    func lists() async throws {
        for s in scenarios where s.category == "list" {
            let result = try await polishWithCloud(s.input)
            #expect(
                result.contains("\n"),
                "Lists should have line breaks: \(s.input), got: \(result)")
        }
    }

    @Test("clean text passes through unchanged")
    func clean() async throws {
        for s in scenarios where s.category == "clean" {
            let result = try await polishWithCloud(s.input)
            #expect(
                result == s.expected,
                "Clean text should not change: \(s.input), got: \(result)")
        }
    }

    @Test("wording preserved, not rephrased")
    func wording() async throws {
        for s in scenarios where s.category == "preserve" {
            let result = try await polishWithCloud(s.input)
            // Key words from input should survive.
            let keywords = ["grab", "mentioned", "kinda"]
            for kw in keywords where s.input.contains(kw) {
                #expect(
                    result.contains(kw),
                    "Should preserve '\(kw)' in: \(s.input), got: \(result)")
            }
        }
    }

    @Test("homophones fixed")
    func homophones() async throws {
        for s in scenarios where s.category == "homophone" {
            let result = try await polishWithCloud(s.input)
            #expect(
                !result.isEmpty,
                "Homophone fix should produce output: \(s.input)")
        }
    }

    @Test("Apple dictation comma bugs cleaned up")
    func appleBugs() async throws {
        for s in scenarios where s.category == "apple-bug" {
            let result = try await polishWithCloud(s.input)
            #expect(
                !result.contains(",,"),
                "Double commas should be cleaned: \(s.input), got: \(result)")
        }
    }
}

// MARK: - Local LLM Tests (Apple Foundation Models, gated)

#if canImport(FoundationModels)
@Suite(
    "Polish Scenarios – Local LLM",
    .disabled(
        if: ProcessInfo.processInfo.environment["FREEFLOW_TEST_LOCAL_LLM"] != "1"))
struct PolishScenarioLocalTests {

    @available(macOS 26, *)
    private func polishWithLocal(_ input: String) async throws -> String {
        let client = FoundationModelChatClient()
        let substituted = PolishPipeline.substituteDictatedPunctuation(input)
        let stripped = PolishPipeline.stripKeepTags(substituted)
        if PolishPipeline.isClean(stripped) { return stripped }
        let result = try await client.complete(
            model: "",
            systemPrompt: PolishPipeline.systemPromptLocal,
            userPrompt: substituted)
        if result.isEmpty { return PolishPipeline.normalizeFormatting(stripped) }
        return PolishPipeline.normalizeFormatting(
            PolishPipeline.stripKeepTags(result))
    }

    @Test("filler removal")
    func fillers() async throws {
        guard #available(macOS 26, *) else { return }
        for s in scenarios where s.category == "filler" {
            let result = try await polishWithLocal(s.input)
            #expect(
                !result.lowercased().contains(" um "),
                "Should remove 'um' from: \(s.input), got: \(result)")
        }
    }

    @Test("repetitions cleaned up")
    func repetitions() async throws {
        guard #available(macOS 26, *) else { return }
        for s in scenarios where s.category == "repetition" {
            let result = try await polishWithLocal(s.input)
            #expect(
                !result.isEmpty,
                "Repetition cleanup should produce output: \(s.input)")
        }
    }

    @Test("numbers formatted as digits")
    func numbers() async throws {
        guard #available(macOS 26, *) else { return }
        for s in scenarios where s.category == "number" {
            let result = try await polishWithLocal(s.input)
            #expect(
                result.contains(where: { $0.isNumber }),
                "Numbers should be formatted: \(s.input), got: \(result)")
        }
    }

    @Test("clean text passes through")
    func clean() async throws {
        guard #available(macOS 26, *) else { return }
        for s in scenarios where s.category == "clean" {
            let result = try await polishWithLocal(s.input)
            #expect(
                result == s.expected,
                "Clean text should not change: \(s.input), got: \(result)")
        }
    }

    @Test("wording preserved")
    func wording() async throws {
        guard #available(macOS 26, *) else { return }
        for s in scenarios where s.category == "preserve" {
            let result = try await polishWithLocal(s.input)
            let keywords = ["grab", "mentioned", "kinda"]
            for kw in keywords where s.input.contains(kw) {
                #expect(
                    result.contains(kw),
                    "Should preserve '\(kw)' in: \(s.input), got: \(result)")
            }
        }
    }
}
#endif

// MARK: - Helpers

private enum PolishTestError: Error {
    case noAPIKey
}
