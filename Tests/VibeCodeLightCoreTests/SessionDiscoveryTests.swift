import Foundation
import Testing
@testable import VibeCodeLightCore

@Test func codexDiscoveryFindsRolloutsAcrossAllYearFolders() throws {
    let temporary = try TemporaryDirectory()
    let oldRollout = temporary.url
        .appending(path: ".codex/sessions/2025/12/31/rollout-old.jsonl")
    let newRollout = temporary.url
        .appending(path: ".codex/sessions/2027/01/01/rollout-new.jsonl")
    try FileManager.default.createDirectory(at: oldRollout.deletingLastPathComponent(), withIntermediateDirectories: true)
    try FileManager.default.createDirectory(at: newRollout.deletingLastPathComponent(), withIntermediateDirectories: true)
    try "old".write(to: oldRollout, atomically: true, encoding: .utf8)
    try "new".write(to: newRollout, atomically: true, encoding: .utf8)
    try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 1)], ofItemAtPath: oldRollout.path)
    try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 2)], ofItemAtPath: newRollout.path)

    let discovery = SessionDiscovery(homeDirectory: temporary.url)

    #expect(discovery.findLatestCodexRollout()?.resolvingSymlinksInPath() == newRollout.resolvingSymlinksInPath())
}

@Test func latestSessionChoosesNewestBetweenCodexAndAntigravity() throws {
    let temporary = try TemporaryDirectory()
    let codex = temporary.url
        .appending(path: ".codex/sessions/2027/01/01/rollout-codex.jsonl")
    let antigravity = temporary.url
        .appending(path: ".gemini/antigravity/brain/session/.system_generated/logs/transcript.jsonl")
    try FileManager.default.createDirectory(at: codex.deletingLastPathComponent(), withIntermediateDirectories: true)
    try FileManager.default.createDirectory(at: antigravity.deletingLastPathComponent(), withIntermediateDirectories: true)
    try "codex".write(to: codex, atomically: true, encoding: .utf8)
    try "antigravity".write(to: antigravity, atomically: true, encoding: .utf8)
    try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 5)], ofItemAtPath: codex.path)
    try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 10)], ofItemAtPath: antigravity.path)

    let discovery = SessionDiscovery(homeDirectory: temporary.url)

    let latest = discovery.findLatestSession()
    #expect(latest?.mode == .antigravity)
    #expect(latest?.url.resolvingSymlinksInPath() == antigravity.resolvingSymlinksInPath())
}

private final class TemporaryDirectory {
    let url: URL

    init() throws {
        url = FileManager.default.temporaryDirectory
            .appending(path: "VibeCodeLightTests-\(UUID().uuidString)", directoryHint: .isDirectory)
            .resolvingSymlinksInPath()
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    deinit {
        try? FileManager.default.removeItem(at: url)
    }
}
