import Testing
@testable import VibeCodeLightCore

@Test func reportDeduplicatorSuppressesOnlyConsecutiveDuplicateReports() {
    var deduplicator = ReportDeduplicator()
    let red = StatusReportBuilder.buildStatusReport(color: RGBColor(red: 255, green: 0, blue: 0), rumble: 0)
    let green = StatusReportBuilder.buildStatusReport(color: RGBColor(red: 0, green: 255, blue: 0), rumble: 0)

    let firstRed = deduplicator.shouldWrite(red)
    let secondRed = deduplicator.shouldWrite(red)
    let firstGreen = deduplicator.shouldWrite(green)
    let secondGreen = deduplicator.shouldWrite(green)

    #expect(firstRed)
    #expect(!secondRed)
    #expect(firstGreen)
    #expect(!secondGreen)

    deduplicator.reset()

    let greenAfterReset = deduplicator.shouldWrite(green)

    #expect(greenAfterReset)
}
