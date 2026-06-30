import Foundation

public enum SessionMode: String, Sendable {
    case antigravity
    case codex
}

public struct SessionLog: Equatable, Sendable {
    public let mode: SessionMode
    public let url: URL

    public init(mode: SessionMode, url: URL) {
        self.mode = mode
        self.url = url
    }
}

public struct SessionDiscovery {
    public let homeDirectory: URL
    private let fileManager: FileManager

    public init(homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser, fileManager: FileManager = .default) {
        self.homeDirectory = homeDirectory
        self.fileManager = fileManager
    }

    public func findLatestAntigravityTranscript() -> URL? {
        let brain = homeDirectory.appending(path: ".gemini/antigravity/brain", directoryHint: .isDirectory)
        guard let enumerator = fileManager.enumerator(
            at: brain,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsPackageDescendants]
        ) else {
            return nil
        }

        return latestURL(in: enumerator.compactMap { item in
            guard let url = item as? URL else { return nil }
            return url.path.hasSuffix("/.system_generated/logs/transcript.jsonl") ? url : nil
        })
    }

    public func findLatestCodexRollout() -> URL? {
        let sessions = homeDirectory.appending(path: ".codex/sessions", directoryHint: .isDirectory)
        guard let enumerator = fileManager.enumerator(
            at: sessions,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsPackageDescendants]
        ) else {
            return nil
        }

        return latestURL(in: enumerator.compactMap { item in
            guard let url = item as? URL else { return nil }
            return url.lastPathComponent.hasPrefix("rollout-") && url.pathExtension == "jsonl" ? url : nil
        })
    }

    public func findLatestSession() -> SessionLog? {
        let antigravity = findLatestAntigravityTranscript()
        let codex = findLatestCodexRollout()
        let antigravityDate = antigravity.flatMap(modificationDate) ?? .distantPast
        let codexDate = codex.flatMap(modificationDate) ?? .distantPast

        if antigravityDate > codexDate, let antigravity {
            return SessionLog(mode: .antigravity, url: antigravity)
        }
        if let codex {
            return SessionLog(mode: .codex, url: codex)
        }
        return antigravity.map { SessionLog(mode: .antigravity, url: $0) }
    }

    private func latestURL(in urls: [URL]) -> URL? {
        urls.max { lhs, rhs in
            (modificationDate(lhs) ?? .distantPast) < (modificationDate(rhs) ?? .distantPast)
        }
    }

    private func modificationDate(_ url: URL) -> Date? {
        try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate
    }
}
