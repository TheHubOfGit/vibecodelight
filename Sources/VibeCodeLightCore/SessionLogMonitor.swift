import Foundation

public final class SessionLogMonitor {
    private let discovery: SessionDiscovery
    private let fileManager: FileManager
    private var currentSession: SessionLog?
    private var lastProcessedStep: String?
    private var lastDiscoveryCheck: TimeInterval = 0
    private var lastSnapshot: SessionFileSnapshot?

    public init(discovery: SessionDiscovery = SessionDiscovery(), fileManager: FileManager = .default) {
        self.discovery = discovery
        self.fileManager = fileManager
    }

    public func poll(now: TimeInterval = Date().timeIntervalSince1970) -> (state: AgentState, session: SessionLog?)? {
        if now - lastDiscoveryCheck > 15.0 || currentSession == nil {
            lastDiscoveryCheck = now
            if let latest = discovery.findLatestSession(), latest != currentSession {
                currentSession = latest
                lastProcessedStep = nil
                lastSnapshot = nil
            }
        }

        guard let currentSession,
              hasChanged(currentSession.url),
              let lines = readRecentLines(from: currentSession.url),
              let lastLine = lines.last else {
            return nil
        }

        guard let object = try? SessionLogParser.parseObject(lastLine) else {
            return nil
        }
        let step = stepIdentifier(for: object, mode: currentSession.mode)
        guard step != lastProcessedStep else {
            return nil
        }
        lastProcessedStep = step

        let parsedState: AgentState
        do {
            parsedState = currentSession.mode == .codex
                ? try SessionLogParser.parseCodexState(from: lastLine)
                : try SessionLogParser.parseAntigravityState(from: lastLine)
        } catch {
            return nil
        }

        if parsedState == .completed,
           !SessionLogParser.pendingFeedbackFiles(in: lines, mode: currentSession.mode).isEmpty
            || SessionLogParser.hasWaitingQuestion(in: lines, mode: currentSession.mode) {
            return (.waiting, currentSession)
        }

        return (parsedState, currentSession)
    }

    private func hasChanged(_ url: URL) -> Bool {
        guard let snapshot = SessionFileSnapshot(url: url, fileManager: fileManager) else {
            return false
        }
        guard snapshot != lastSnapshot else {
            return false
        }
        lastSnapshot = snapshot
        return true
    }

    private func stepIdentifier(for object: [String: Any], mode: SessionMode) -> String {
        if mode == .antigravity {
            return String(describing: object["step_index"] ?? UUID().uuidString)
        }
        return String(describing: object["timestamp"] ?? UUID().uuidString)
    }

    private func readRecentLines(from url: URL) -> [String]? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        let text = String(decoding: data.suffix(65_536), as: UTF8.self)
        return text.split(separator: "\n").map(String.init).filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }
}

private struct SessionFileSnapshot: Equatable {
    let url: URL
    let size: UInt64
    let modificationDate: Date

    init?(url: URL, fileManager: FileManager) {
        guard let attributes = try? fileManager.attributesOfItem(atPath: url.path),
              let size = attributes[.size] as? NSNumber,
              let modificationDate = attributes[.modificationDate] as? Date else {
            return nil
        }
        self.url = url
        self.size = size.uint64Value
        self.modificationDate = modificationDate
    }
}
