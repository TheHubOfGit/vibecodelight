import Testing
@testable import VibeCodeLightCore

@Test func statusReportUsesPSMoveLayout() {
    let report = StatusReportBuilder.buildStatusReport(color: RGBColor(red: 0, green: 255, blue: 0), rumble: 0xFF)

    #expect(report.count == 49)
    #expect(report[0] == 0x02)
    #expect(Array(report[1...4]) == [0x00, 0, 255, 0])
    #expect(Array(report[5...6]) == [0x00, 0xFF])
    #expect(report.dropFirst(7).allSatisfy { $0 == 0x00 })
}

@Test func colorSwitchDoesNotRumbleWhenVibrationDisabled() {
    var transition = LightTransitionState(previousColor: RGBColor(red: 255, green: 0, blue: 0), rumbleUntil: 0)
    let settings = VibrationSettings(enabled: false, durationSeconds: 0.10)

    let report = StatusReportBuilder.makeStatusReport(
        color: RGBColor(red: 0, green: 255, blue: 0),
        now: 10.0,
        transition: &transition,
        vibration: settings
    )

    #expect(report[6] == 0x00)
    #expect(transition.previousColor == RGBColor(red: 0, green: 255, blue: 0))
    #expect(transition.rumbleUntil == 0)
}

@Test func colorSwitchRumblesForSelectedDurationWhenEnabled() {
    var transition = LightTransitionState(previousColor: RGBColor(red: 255, green: 0, blue: 0), rumbleUntil: 0)
    let settings = VibrationSettings(enabled: true, durationSeconds: 0.25)

    let report = StatusReportBuilder.makeStatusReport(
        color: RGBColor(red: 0, green: 255, blue: 0),
        now: 10.0,
        transition: &transition,
        vibration: settings
    )

    #expect(report[6] == VibrationSettings.strength)
    #expect(transition.rumbleUntil == 10.25)
}

@Test func sameColorDoesNotRestartRumble() {
    var transition = LightTransitionState(previousColor: RGBColor(red: 255, green: 255, blue: 0), rumbleUntil: 0)
    let settings = VibrationSettings(enabled: true, durationSeconds: 0.25)

    let report = StatusReportBuilder.makeStatusReport(
        color: RGBColor(red: 255, green: 255, blue: 0),
        now: 10.0,
        transition: &transition,
        vibration: settings
    )

    #expect(report[6] == 0x00)
    #expect(transition.rumbleUntil == 0)
}
