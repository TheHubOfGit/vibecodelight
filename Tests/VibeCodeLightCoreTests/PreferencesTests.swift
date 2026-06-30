import Testing
@testable import VibeCodeLightCore

@Test func defaultPreferencesMapStatesToExpectedColors() {
    let preferences = LightPreferences.defaults

    #expect(preferences.color(for: .idle) == .off)
    #expect(preferences.color(for: .thinking) == RGBColor(red: 255, green: 0, blue: 0))
    #expect(preferences.color(for: .completed) == RGBColor(red: 0, green: 255, blue: 0))
    #expect(preferences.color(for: .waiting) == RGBColor(red: 255, green: 255, blue: 0))
    #expect(preferences.vibration == VibrationSettings(enabled: false, durationSeconds: 0.10))
    #expect(preferences.pollingInterval == .efficient)
}

@Test func customPreferencesMapStatesToConfiguredColors() {
    let preferences = LightPreferences(
        vibration: VibrationSettings(enabled: true, durationSeconds: 0.50),
        pollingInterval: .responsive,
        thinkingColor: RGBColor(red: 1, green: 2, blue: 3),
        completedColor: RGBColor(red: 4, green: 5, blue: 6),
        waitingColor: RGBColor(red: 7, green: 8, blue: 9)
    )

    #expect(preferences.color(for: .idle) == .off)
    #expect(preferences.color(for: .thinking) == RGBColor(red: 1, green: 2, blue: 3))
    #expect(preferences.color(for: .completed) == RGBColor(red: 4, green: 5, blue: 6))
    #expect(preferences.color(for: .waiting) == RGBColor(red: 7, green: 8, blue: 9))
    #expect(preferences.pollingInterval == .responsive)
}

@Test func rgbColorPersistsAsHexString() throws {
    let color = RGBColor(red: 12, green: 34, blue: 56)

    #expect(color.hexString == "#0C2238")
    #expect(try RGBColor(hexString: "#0C2238") == color)
    #expect(try RGBColor(hexString: "0C2238") == color)
}

@Test func pollingIntervalProvidesMenuOptionsAndFallback() {
    #expect(PollingInterval.allCases == [.efficient, .responsive, .fast])
    #expect(PollingInterval.efficient.seconds == 0.50)
    #expect(PollingInterval.responsive.seconds == 0.25)
    #expect(PollingInterval.fast.seconds == 0.05)
    #expect(PollingInterval.efficient.label == "0.5s")
    #expect(PollingInterval.responsive.label == "0.25s")
    #expect(PollingInterval.fast.label == "0.05s")
    #expect(PollingInterval(seconds: 0.25) == .responsive)
    #expect(PollingInterval(seconds: 0.10) == .efficient)
}
