import Testing
import Foundation
@testable import FreeFlowKit

// Dump actual LLM outputs for all scenarios so we can see real quality.
// Run with: FREEFLOW_TEST_DUMP=1 FREEFLOW_TEST_OPENAI=1 FREEFLOW_TEST_LOCAL_LLM=1 swift test --filter "PolishScenarioDump"

// swiftlint:disable line_length

/// A dump scenario with one or more acceptable outputs.
private struct DumpScenario {
    let category: String
    let input: String
    let accepted: [String]

    init(_ category: String, _ input: String, _ accepted: String...) {
        self.category = category
        self.input = input
        self.accepted = accepted
    }

    func matches(_ output: String) -> Bool {
        accepted.contains(output)
    }
}

private let dumpScenarios: [DumpScenario] = [
    DumpScenario("filler", "um so I was thinking we should um probably update the documentation", "I was thinking we should probably update the documentation."),
    DumpScenario("filler", "like I basically just need to uh figure out the API rate limits you know", "I just need to figure out the API rate limits.", "I need to figure out the API rate limits."),
    DumpScenario("filler", "okay so basically what happened was the server crashed at 3 AM", "The server crashed at 3 AM.", "The server crashed at 3 a.m."),
    DumpScenario("filler", "yeah no totally I agree with that approach", "I agree with that approach."),
    DumpScenario("discourse", "so the thing is we need more budget for Q3", "We need more budget for Q3."),
    DumpScenario("discourse", "honestly I think the current design is fine", "Honestly, I think the current design is fine."),
    DumpScenario("thinking", "hmm I think the best approach would be to refactor first", "I think the best approach would be to refactor first."),
    DumpScenario("thinking", "uh huh so the meeting is at 3", "The meeting is at 3."),
    DumpScenario("correction", "send the report to John no wait send it to Sarah instead", "Send the report to Sarah."),
    DumpScenario("correction", "the meeting is at 2 sorry 3 PM tomorrow", "The meeting is at 3 PM tomorrow.", "The meeting is at 3 p.m. tomorrow."),
    DumpScenario("correction", "we have five hundred no wait five thousand active users", "We have 5,000 active users.", "We have 5000 active users."),
    DumpScenario("backtrack", "the cost is two actually three hundred dollars per month", "The cost is $300 per month."),
    DumpScenario("number", "the conversion rate is twenty three point five percent", "The conversion rate is 23.5%."),
    DumpScenario("number", "it costs ninety nine dollars and ninety nine cents", "It costs $99.99.", "It costs $99.99"),
    DumpScenario("number", "version three point fourteen point one", "Version 3.14.1"),
    DumpScenario("list", "the priorities are first fix the login bug second add caching third write documentation", "The priorities are:\n1. Fix the login bug\n2. Add caching\n3. Write documentation"),
    DumpScenario("list", "I need to buy eggs milk bread butter and cheese", "I need to buy:\n- Eggs\n- Milk\n- Bread\n- Butter\n- Cheese"),
    DumpScenario("list", "please order five monitors three keyboards and ten mice", "Please order:\n- 5 monitors\n- 3 keyboards\n- 10 mice"),
    DumpScenario("capitalization", "i went to new york last week and met with john from google", "I went to New York last week and met with John from Google."),
    DumpScenario("capitalization", "we're using kubernetes on aws with a postgres database", "We're using Kubernetes on AWS with a Postgres database.", "We are using Kubernetes on AWS with a Postgres database."),
    DumpScenario("homophone", "I need to by some groceries", "I need to buy some groceries."),
    DumpScenario("homophone", "their going to be late for the meeting", "They're going to be late for the meeting.", "They are going to be late for the meeting.", "They\u{2019}re going to be late for the meeting."),
    DumpScenario("homophone", "its important that it's configuration is correct", "It's important that its configuration is correct.", "It is important that its configuration is correct.", "It\u{2019}s important that its configuration is correct."),
    DumpScenario("apple-bug", "I will be there at 3, PM,, tomorrow,", "I will be there at 3 PM tomorrow.", "I will be there at 3 p.m. tomorrow.", "I will be there at 3:00 PM tomorrow."),
    DumpScenario("apple-bug", "Let me know if you have any, questions, about the, project.", "Let me know if you have any questions about the project."),
    DumpScenario("apple-bug", "the report is due due on Friday", "The report is due on Friday."),
    DumpScenario("run-on", "so the thing is we tried to deploy on Friday but the tests failed and then we had to roll back and then on Monday we fixed the issue and redeployed and it worked", "We tried to deploy on Friday, but the tests failed, so we had to roll back. On Monday, we fixed the issue and redeployed, and it worked.", "We tried to deploy on Friday but the tests failed. We had to roll back. On Monday we fixed the issue and redeployed, and it worked."),
    DumpScenario("false-start", "what if we no that won't work let's just use the existing approach", "Let's just use the existing approach."),
    DumpScenario("false-start", "I was going to say but never mind the point is we need more testing", "The point is we need more testing."),
    DumpScenario("url", "check out our website at www dot example dot com", "Check out our website at www.example.com."),
    DumpScenario("url", "send it to john at example dot com", "Send it to john@example.com.", "Send it to john@example.com"),
    DumpScenario("preserve", "I wanted to grab some coffee before the meeting.", "I wanted to grab some coffee before the meeting."),
    DumpScenario("preserve", "The thing is kinda broken.", "The thing is kinda broken."),
    DumpScenario("emphasis", "no no no that's completely wrong we need to start over", "No, no, no, that's completely wrong. We need to start over.", "No, no, no. That's completely wrong. We need to start over."),
    DumpScenario("emphasis", "this is really really important please don't forget", "This is really really important. Please don't forget.", "This is really important. Please don't forget."),
]
// swiftlint:enable line_length

private func runPipeline(
    input: String,
    systemPrompt: String,
    client: any PolishChatClient
) async -> String {
    let substituted = PolishPipeline.substituteDictatedPunctuation(input)
    let stripped = PolishPipeline.stripKeepTags(substituted)
    if PolishPipeline.isClean(stripped) { return stripped }
    do {
        let raw = try await client.complete(
            model: PolishPipeline.polishModel,
            systemPrompt: systemPrompt,
            userPrompt: PolishPipeline.buildUserPrompt(
                substituted, context: AppContext.empty))
        if raw.isEmpty { return "[empty] \(PolishPipeline.normalizeFormatting(stripped))" }
        return PolishPipeline.normalizeFormatting(
            PolishPipeline.stripKeepTags(raw))
    } catch {
        return "[error] \(error)"
    }
}

@Suite(
    "Polish Scenario Dump – Cloud",
    .disabled(
        if: ProcessInfo.processInfo.environment["FREEFLOW_TEST_DUMP"] != "1"
            || ProcessInfo.processInfo.environment["FREEFLOW_TEST_OPENAI"] != "1"))
struct PolishScenarioDumpCloud {
    @Test("cloud LLM results for all scenarios")
    func dump() async throws {
        guard let apiKey = ProcessInfo.processInfo.environment["OPENAI_API_KEY"],
            !apiKey.isEmpty
        else { return }
        let client = OpenAIChatClient(apiKey: apiKey)

        print("\n=== CLOUD LLM (systemPromptEnglish + gpt-4.1-nano) ===\n")
        var matches = 0
        for s in dumpScenarios {
            let result = await runPipeline(
                input: s.input,
                systemPrompt: PolishPipeline.systemPromptEnglish,
                client: client)
            let isMatch = s.matches(result)
            if isMatch { matches += 1 }
            let tag = isMatch ? "MATCH" : "DIFF"
            print("[\(s.category)] \(tag)")
            print("  Input:    \(s.input)")
            print("  Output:   \(result)")
            if !isMatch {
                print("  Expected: \(s.accepted[0])")
            }
            print()
        }
        print("Score: \(matches)/\(dumpScenarios.count)\n")
    }
}

#if canImport(FoundationModels)
@Suite(
    "Polish Scenario Dump – Local",
    .disabled(
        if: ProcessInfo.processInfo.environment["FREEFLOW_TEST_DUMP"] != "1"
            || ProcessInfo.processInfo.environment["FREEFLOW_TEST_LOCAL_LLM"] != "1"))
struct PolishScenarioDumpLocal {
    @Test("local LLM results for all scenarios")
    func dump() async throws {
        guard #available(macOS 26, *) else { return }
        let client = FoundationModelChatClient()

        print("\n=== LOCAL LLM (systemPromptLocal + Apple Foundation Models) ===\n")
        var matches = 0
        for s in dumpScenarios {
            let substituted = PolishPipeline.substituteDictatedPunctuation(s.input)
            let stripped = PolishPipeline.stripKeepTags(substituted)
            if PolishPipeline.isClean(stripped) {
                let isMatch = s.matches(stripped)
                if isMatch { matches += 1 }
                let tag = isMatch ? "MATCH" : "DIFF"
                print("[\(s.category)] \(tag) [isClean]")
                print("  Input:    \(s.input)")
                print("  Output:   \(stripped)")
                if !isMatch {
                    print("  Expected: \(s.accepted[0])")
                }
                print()
                continue
            }
            do {
                let raw = try await client.complete(
                    model: "",
                    systemPrompt: PolishPipeline.systemPromptLocal,
                    userPrompt: substituted)
                let result = PolishPipeline.normalizeFormatting(
                    PolishPipeline.stripKeepTags(raw.isEmpty ? stripped : raw))
                let isMatch = s.matches(result)
                if isMatch { matches += 1 }
                let tag = isMatch ? "MATCH" : "DIFF"
                print("[\(s.category)] \(tag)")
                print("  Input:    \(s.input)")
                print("  Output:   \(result)")
                if !isMatch {
                    print("  Expected: \(s.accepted[0])")
                }
                print()
            } catch {
                print("[\(s.category)] ERROR: \(error)")
                print("  Input: \(s.input)\n")
            }
        }
        print("Score: \(matches)/\(dumpScenarios.count)\n")
    }
}
#endif
