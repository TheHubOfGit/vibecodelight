public struct ReportDeduplicator: Sendable {
    private var lastReport: [UInt8]?

    public init() {}

    public mutating func shouldWrite(_ report: [UInt8]) -> Bool {
        guard report != lastReport else {
            return false
        }
        lastReport = report
        return true
    }

    public mutating func reset() {
        lastReport = nil
    }
}
