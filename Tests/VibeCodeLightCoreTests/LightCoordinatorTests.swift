import Testing
@testable import VibeCodeLightCore

@Test func coordinatorRefreshSendsRumbleOffAfterVibrationDeadline() {
    let output = RecordingLightOutput()
    let coordinator = LightCoordinator(output: output)
    let preferences = LightPreferences(
        vibration: VibrationSettings(enabled: true, durationSeconds: 0.10),
        thinkingColor: RGBColor(red: 255, green: 0, blue: 0),
        completedColor: RGBColor(red: 0, green: 255, blue: 0),
        waitingColor: RGBColor(red: 255, green: 255, blue: 0)
    )

    coordinator.update(state: .thinking, preferences: preferences, now: 10.0)
    coordinator.update(state: .completed, preferences: preferences, now: 10.1)
    coordinator.refresh(preferences: preferences, now: 10.3)

    #expect(output.reports.count == 3)
    #expect(output.reports[0][6] == 0x00)
    #expect(output.reports[1][6] == VibrationSettings.strength)
    #expect(output.reports[2][6] == 0x00)
    #expect(Array(output.reports[2][1...4]) == [0x00, 0, 255, 0])
}

@Test func clearingCompletedStateTurnsLightOffWithoutVibration() {
    let output = RecordingLightOutput()
    let coordinator = LightCoordinator(output: output)
    let preferences = LightPreferences(
        vibration: VibrationSettings(enabled: true, durationSeconds: 0.10),
        thinkingColor: RGBColor(red: 255, green: 0, blue: 0),
        completedColor: RGBColor(red: 0, green: 255, blue: 0),
        waitingColor: RGBColor(red: 255, green: 255, blue: 0)
    )

    coordinator.update(state: .completed, preferences: preferences, now: 10.0)
    coordinator.refresh(preferences: preferences, now: 10.2)
    coordinator.clear(preferences: preferences, now: 10.3)

    #expect(output.reports.count == 2)
    #expect(Array(output.reports[1][1...4]) == [0x00, 0, 0, 0])
    #expect(output.reports[1][6] == 0x00)
}

@Test func completedStateDoesNotAutoClearUntilTargetAppRegainsFocus() {
    let output = RecordingLightOutput()
    let coordinator = LightCoordinator(output: output)
    let preferences = testPreferences(vibrationEnabled: true)
    let targetApps: Set<String> = ["Codex"]

    coordinator.update(state: .completed, preferences: preferences, now: 10.0)
    coordinator.autoClearIfNeeded(
        frontmostApp: "Codex",
        targetApps: targetApps,
        preferences: preferences,
        now: 14.0
    )

    #expect(coordinator.state == .completed)
    #expect(coordinator.manuallyCleared == false)
    #expect(Array(output.reports.last?[1...4] ?? []) == [0x00, 0, 255, 0])
    #expect(output.reports.last?[6] == 0x00)

    coordinator.autoClearIfNeeded(
        frontmostApp: "Finder",
        targetApps: targetApps,
        preferences: preferences,
        now: 14.1
    )
    coordinator.autoClearIfNeeded(
        frontmostApp: "Codex",
        targetApps: targetApps,
        preferences: preferences,
        now: 14.2
    )

    #expect(coordinator.manuallyCleared == true)
    #expect(Array(output.reports.last?[1...4] ?? []) == [0x00, 0, 0, 0])
    #expect(output.reports.last?[6] == 0x00)
}

@Test func enteringThinkingStateDoesNotVibrate() {
    let output = RecordingLightOutput()
    let coordinator = LightCoordinator(output: output)
    let preferences = testPreferences(vibrationEnabled: true)

    coordinator.update(state: .thinking, preferences: preferences, now: 10.0)

    #expect(output.reports.count == 1)
    #expect(Array(output.reports[0][1...4]) == [0x00, 255, 0, 0])
    #expect(output.reports[0][6] == 0x00)
}

@Test func refreshWithoutReportChangeDoesNotWriteAgain() {
    let output = RecordingLightOutput()
    let coordinator = LightCoordinator(output: output)
    let preferences = testPreferences(vibrationEnabled: true)

    coordinator.update(state: .thinking, preferences: preferences, now: 10.0)
    coordinator.refresh(preferences: preferences, now: 10.5)
    coordinator.refresh(preferences: preferences, now: 11.0)

    #expect(output.reports.count == 1)
    #expect(Array(output.reports[0][1...4]) == [0x00, 255, 0, 0])
    #expect(output.reports[0][6] == 0x00)
}

@Test func completingFromThinkingVibrates() {
    let output = RecordingLightOutput()
    let coordinator = LightCoordinator(output: output)
    let preferences = testPreferences(vibrationEnabled: true)

    coordinator.update(state: .thinking, preferences: preferences, now: 10.0)
    coordinator.update(state: .completed, preferences: preferences, now: 11.0)

    #expect(output.reports.count == 2)
    #expect(Array(output.reports[1][1...4]) == [0x00, 0, 255, 0])
    #expect(output.reports[1][6] == VibrationSettings.strength)
}

@Test func completedVibrationExposesRumbleOffDeadline() {
    let output = RecordingLightOutput()
    let coordinator = LightCoordinator(output: output)
    let preferences = testPreferences(vibrationEnabled: true)

    coordinator.update(state: .thinking, preferences: preferences, now: 10.0)
    coordinator.update(state: .completed, preferences: preferences, now: 11.0)

    #expect(coordinator.nextRumbleOffTime(preferences: preferences, now: 11.05) == 11.10)

    coordinator.refresh(preferences: preferences, now: 11.11)

    #expect(coordinator.nextRumbleOffTime(preferences: preferences, now: 11.11) == nil)
}

@Test func waitingFromThinkingVibrates() {
    let output = RecordingLightOutput()
    let coordinator = LightCoordinator(output: output)
    let preferences = testPreferences(vibrationEnabled: true)

    coordinator.update(state: .thinking, preferences: preferences, now: 10.0)
    coordinator.update(state: .waiting, preferences: preferences, now: 11.0)

    #expect(output.reports.count == 2)
    #expect(Array(output.reports[1][1...4]) == [0x00, 255, 255, 0])
    #expect(output.reports[1][6] == VibrationSettings.strength)
}

@Test func repeatedCompletedUpdateKeepsPulseAliveUntilDeadline() {
    let output = RecordingLightOutput()
    let coordinator = LightCoordinator(output: output)
    let preferences = testPreferences(vibrationEnabled: true)

    coordinator.update(state: .thinking, preferences: preferences, now: 10.0)
    coordinator.update(state: .completed, preferences: preferences, now: 11.0)
    coordinator.update(state: .completed, preferences: preferences, now: 11.05)
    coordinator.refresh(preferences: preferences, now: 11.11)

    #expect(output.reports.count == 3)
    #expect(output.reports[1][6] == VibrationSettings.strength)
    #expect(output.reports[2][6] == 0x00)
}

@Test func enteringCompletedWithoutThinkingDoesNotVibrate() {
    let output = RecordingLightOutput()
    let coordinator = LightCoordinator(output: output)
    let preferences = testPreferences(vibrationEnabled: true)

    coordinator.update(state: .completed, preferences: preferences, now: 10.0)

    #expect(output.reports.count == 1)
    #expect(Array(output.reports[0][1...4]) == [0x00, 0, 255, 0])
    #expect(output.reports[0][6] == 0x00)
}

@Test func enteringThinkingAfterClearDoesNotContinueOldCompletedPulse() {
    let output = RecordingLightOutput()
    let coordinator = LightCoordinator(output: output)
    let preferences = testPreferences(vibrationEnabled: true)

    coordinator.update(state: .thinking, preferences: preferences, now: 10.0)
    coordinator.update(state: .completed, preferences: preferences, now: 11.0)
    coordinator.clear(preferences: preferences, now: 11.02)
    coordinator.update(state: .thinking, preferences: preferences, now: 11.04)

    #expect(output.reports.count == 4)
    #expect(output.reports[1][6] == VibrationSettings.strength)
    #expect(output.reports[2][6] == 0x00)
    #expect(Array(output.reports[3][1...4]) == [0x00, 255, 0, 0])
    #expect(output.reports[3][6] == 0x00)
}

private func testPreferences(vibrationEnabled: Bool) -> LightPreferences {
    LightPreferences(
        vibration: VibrationSettings(enabled: vibrationEnabled, durationSeconds: 0.10),
        thinkingColor: RGBColor(red: 255, green: 0, blue: 0),
        completedColor: RGBColor(red: 0, green: 255, blue: 0),
        waitingColor: RGBColor(red: 255, green: 255, blue: 0)
    )
}

private final class RecordingLightOutput: LightOutput {
    var deviceCount = 1
    var reports: [[UInt8]] = []
    var reconnectCount = 0
    var turnedOff = false

    func reconnect() {
        reconnectCount += 1
    }

    func write(report: [UInt8]) {
        reports.append(report)
    }

    func turnOff() {
        turnedOff = true
    }
}
