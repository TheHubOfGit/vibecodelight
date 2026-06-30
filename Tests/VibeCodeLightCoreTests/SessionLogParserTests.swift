import Foundation
import Testing
@testable import VibeCodeLightCore

@Test func codexTaskCompleteMapsToCompleted() throws {
    let line = #"{"type":"event_msg","payload":{"type":"task_complete"}}"#

    #expect(try SessionLogParser.parseCodexState(from: line) == .completed)
}

@Test func codexAskQuestionFunctionCallMapsToWaiting() throws {
    let line = #"{"type":"response_item","payload":{"type":"function_call","name":"ask_question"}}"#

    #expect(try SessionLogParser.parseCodexState(from: line) == .waiting)
}

@Test func codexOtherFunctionCallMapsToThinking() throws {
    let line = #"{"type":"response_item","payload":{"type":"function_call","name":"exec_command"}}"#

    #expect(try SessionLogParser.parseCodexState(from: line) == .thinking)
}

@Test func antigravityPlannerResponseWithoutToolsMapsToCompleted() throws {
    let line = #"{"type":"PLANNER_RESPONSE","source":"MODEL","tool_calls":[]}"#

    #expect(try SessionLogParser.parseAntigravityState(from: line) == .completed)
}

@Test func antigravityAskQuestionMapsToWaiting() throws {
    let line = #"{"type":"PLANNER_RESPONSE","source":"MODEL","tool_calls":[{"name":"ask_question"}]}"#

    #expect(try SessionLogParser.parseAntigravityState(from: line) == .waiting)
}

@Test func antigravityToolCallMapsToThinking() throws {
    let line = #"{"type":"PLANNER_RESPONSE","source":"MODEL","tool_calls":[{"name":"write_to_file"}]}"#

    #expect(try SessionLogParser.parseAntigravityState(from: line) == .thinking)
}

@Test func pendingFeedbackFileIsDetectedAndApprovalClearsIt() throws {
    let lines = [
        #"{"type":"USER_INPUT","content":"start"}"#,
        #"{"tool_calls":[{"name":"write_to_file","args":{"TargetFile":"/tmp/spec.md","ArtifactMetadata":{"RequestFeedback":true}}}]}"#,
        #"{"type":"USER_INPUT","content":"The user has approved this document Comments on artifact URI: file:///tmp/spec.md"}"#
    ]

    #expect(SessionLogParser.pendingFeedbackFiles(in: lines, mode: .antigravity).isEmpty)
}

@Test func codexWaitingStatusDetectsRecentAskQuestion() {
    let lines = [
        #"{"type":"event_msg","payload":{"type":"user_message"}}"#,
        #"{"type":"response_item","payload":{"type":"function_call","name":"ask_question"}}"#
    ]

    #expect(SessionLogParser.hasWaitingQuestion(in: lines, mode: .codex))
}
