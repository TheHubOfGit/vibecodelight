import Foundation
import Testing
@testable import VibeCodeLightCore

@Test func unchangedLogMetadataSkipsParsingEvenWhenContentsChange() throws {
    let temporary = try MonitorTemporaryDirectory()
    let rollout = temporary.url
        .appending(path: ".codex/sessions/2027/01/01/rollout-codex.jsonl")
    try FileManager.default.createDirectory(at: rollout.deletingLastPathComponent(), withIntermediateDirectories: true)

    let firstLine = #"{"timestamp":"111","type":"event_msg","payload":{"type":"task_complete"},"pad":"xxxxxxxxx"}"#
    let secondLine = #"{"timestamp":"222","type":"response_item","payload":{"type":"function_call","name":"exec"}}"#
    #expect(firstLine.utf8.count == secondLine.utf8.count)

    let fixedDate = Date(timeIntervalSince1970: 100)
    try firstLine.write(to: rollout, atomically: true, encoding: .utf8)
    try FileManager.default.setAttributes([.modificationDate: fixedDate], ofItemAtPath: rollout.path)

    let monitor = SessionLogMonitor(discovery: SessionDiscovery(homeDirectory: temporary.url))
    #expect(monitor.poll(now: 100)?.state == .completed)

    try secondLine.write(to: rollout, atomically: true, encoding: .utf8)
    try FileManager.default.setAttributes([.modificationDate: fixedDate], ofItemAtPath: rollout.path)

    #expect(monitor.poll(now: 100.5) == nil)

    try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 101)], ofItemAtPath: rollout.path)

    #expect(monitor.poll(now: 101)?.state == .thinking)
}

private final class MonitorTemporaryDirectory {
    let url: URL

    init() throws {
        url = FileManager.default.temporaryDirectory
            .appending(path: "VibeCodeLightMonitorTests-\(UUID().uuidString)", directoryHint: .isDirectory)
            .resolvingSymlinksInPath()
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    }

    deinit {
        try? FileManager.default.removeItem(at: url)
    }
}
