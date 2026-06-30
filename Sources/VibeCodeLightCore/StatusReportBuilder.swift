import Foundation

public enum StatusReportBuilder {
    public static let reportLength = 49

    public static func buildStatusReport(color: RGBColor, rumble: UInt8 = 0) -> [UInt8] {
        var report: [UInt8] = [0x02, 0x00, color.red, color.green, color.blue, 0x00, rumble]
        report.append(contentsOf: Array(repeating: 0x00, count: reportLength - report.count))
        return report
    }

    public static func makeStatusReport(
        color: RGBColor,
        now: TimeInterval,
        transition: inout LightTransitionState,
        vibration: VibrationSettings,
        startVibrationOnColorChange: Bool = true,
        continueExistingVibration: Bool = true,
        cancelExistingVibration: Bool = false
    ) -> [UInt8] {
        if cancelExistingVibration {
            transition.rumbleUntil = 0
        }

        if color != transition.previousColor {
            if vibration.enabled && startVibrationOnColorChange {
                transition.rumbleUntil = now + vibration.durationSeconds
            }
            transition.previousColor = color
        }

        let rumble: UInt8 = vibration.enabled && continueExistingVibration && now < transition.rumbleUntil ? VibrationSettings.strength : 0x00
        return buildStatusReport(color: color, rumble: rumble)
    }
}
