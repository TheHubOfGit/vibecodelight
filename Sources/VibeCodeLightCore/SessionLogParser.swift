import Foundation

public enum SessionLogParser {
    public static func parseCodexState(from line: String) throws -> AgentState {
        let object = try parseObject(line)
        let msgType = object["type"] as? String
        let payload = object["payload"] as? [String: Any]
        let payloadType = payload?["type"] as? String

        if payloadType == "task_complete" {
            return .completed
        }
        if msgType == "response_item", payloadType == "function_call" {
            return (payload?["name"] as? String) == "ask_question" ? .waiting : .thinking
        }
        return .thinking
    }

    public static func parseAntigravityState(from line: String) throws -> AgentState {
        let object = try parseObject(line)
        let source = object["source"] as? String
        let msgType = object["type"] as? String
        let toolCalls = object["tool_calls"] as? [[String: Any]] ?? []

        if source == "MODEL", msgType == "PLANNER_RESPONSE" {
            if toolCalls.isEmpty {
                return .completed
            }
            return toolCalls.contains { ($0["name"] as? String) == "ask_question" } ? .waiting : .thinking
        }
        return .thinking
    }

    public static func pendingFeedbackFiles(in lines: [String], mode: SessionMode) -> Set<String> {
        var latestUserInputIndex = -1
        for (index, line) in lines.enumerated() where !line.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            guard let object = try? parseObject(line) else { continue }
            if mode == .antigravity, object["type"] as? String == "USER_INPUT" {
                latestUserInputIndex = index
            } else if mode == .codex,
                      object["type"] as? String == "event_msg",
                      (object["payload"] as? [String: Any])?["type"] as? String == "user_message" {
                latestUserInputIndex = index
            }
        }

        var pending = Set<String>()
        let start = max(0, latestUserInputIndex)
        for line in lines.dropFirst(start) {
            guard let object = try? parseObject(line) else { continue }
            collectFeedbackFiles(from: object, into: &pending)
            if mode == .antigravity,
               object["type"] as? String == "USER_INPUT",
               let content = object["content"] as? String,
               content.contains("The user has approved this document") {
                removeApprovedFile(from: content, pending: &pending)
            }
        }
        return pending
    }

    public static func hasWaitingQuestion(in lines: [String], mode: SessionMode) -> Bool {
        for line in lines.reversed() where !line.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            guard let object = try? parseObject(line) else { continue }

            if mode == .antigravity {
                if let toolCalls = object["tool_calls"] as? [[String: Any]],
                   toolCalls.contains(where: { ($0["name"] as? String) == "ask_question" }) {
                    return true
                }
                if object["type"] as? String == "USER_INPUT" {
                    return false
                }
            } else {
                let payload = object["payload"] as? [String: Any]
                if object["type"] as? String == "response_item",
                   payload?["type"] as? String == "function_call",
                   payload?["name"] as? String == "ask_question" {
                    return true
                }
                if object["type"] as? String == "event_msg",
                   payload?["type"] as? String == "user_message" {
                    return false
                }
            }
        }
        return false
    }

    public static func parseObject(_ line: String) throws -> [String: Any] {
        let data = Data(line.utf8)
        let value = try JSONSerialization.jsonObject(with: data)
        return value as? [String: Any] ?? [:]
    }

    private static func collectFeedbackFiles(from object: [String: Any], into pending: inout Set<String>) {
        guard let toolCalls = object["tool_calls"] as? [[String: Any]] else { return }
        for call in toolCalls {
            guard let name = call["name"] as? String,
                  ["write_to_file", "replace_file_content", "multi_replace_file_content"].contains(name) else {
                continue
            }
            let args = normalizedDictionary(call["args"])
            let metadata = normalizedDictionary(args["ArtifactMetadata"])
            guard metadata["RequestFeedback"] as? Bool == true,
                  let targetFile = args["TargetFile"] as? String else {
                continue
            }
            pending.insert(targetFile.trimmingCharacters(in: CharacterSet(charactersIn: "\"'")))
        }
    }

    private static func removeApprovedFile(from content: String, pending: inout Set<String>) {
        let marker = "Comments on artifact URI: file://"
        guard let range = content.range(of: marker) else { return }
        let suffix = content[range.upperBound...]
        let encodedPath = suffix.split(whereSeparator: \.isWhitespace).first.map(String.init) ?? ""
        let approvedPath = encodedPath.removingPercentEncoding ?? encodedPath
        pending.remove(approvedPath)
    }

    private static func normalizedDictionary(_ value: Any?) -> [String: Any] {
        if let dictionary = value as? [String: Any] {
            return dictionary
        }
        if let string = value as? String,
           let data = string.data(using: .utf8),
           let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            return object
        }
        return [:]
    }
}
