import Foundation

public enum AgentState: String, CaseIterable, Sendable {
    case idle
    case thinking
    case completed
    case waiting
}

public struct RGBColor: Codable, Equatable, Sendable {
    public static let off = RGBColor(red: 0, green: 0, blue: 0)

    public let red: UInt8
    public let green: UInt8
    public let blue: UInt8

    public init(red: UInt8, green: UInt8, blue: UInt8) {
        self.red = red
        self.green = green
        self.blue = blue
    }

    public init(hexString: String) throws {
        let cleaned = hexString.trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingPrefix("#")
        guard cleaned.count == 6, let value = UInt32(cleaned, radix: 16) else {
            throw RGBColorError.invalidHexString(hexString)
        }
        red = UInt8((value >> 16) & 0xFF)
        green = UInt8((value >> 8) & 0xFF)
        blue = UInt8(value & 0xFF)
    }

    public var hexString: String {
        String(format: "#%02X%02X%02X", red, green, blue)
    }
}

public enum RGBColorError: Error, Equatable {
    case invalidHexString(String)
}

public struct VibrationSettings: Equatable, Sendable {
    public static let strength: UInt8 = 0xFF

    public var enabled: Bool
    public var durationSeconds: TimeInterval

    public init(enabled: Bool, durationSeconds: TimeInterval) {
        self.enabled = enabled
        self.durationSeconds = durationSeconds
    }
}

public enum PollingInterval: Double, CaseIterable, Equatable, Hashable, Sendable {
    case efficient = 0.50
    case responsive = 0.25
    case fast = 0.05

    public init(seconds: TimeInterval) {
        self = Self.allCases.first { abs($0.seconds - seconds) < 0.001 } ?? .efficient
    }

    public var seconds: TimeInterval {
        rawValue
    }

    public var label: String {
        switch self {
        case .efficient:
            "0.5s"
        case .responsive:
            "0.25s"
        case .fast:
            "0.05s"
        }
    }
}

public struct LightPreferences: Equatable, Sendable {
    public static let defaults = LightPreferences(
        vibration: VibrationSettings(enabled: false, durationSeconds: 0.10),
        pollingInterval: .efficient,
        thinkingColor: RGBColor(red: 255, green: 0, blue: 0),
        completedColor: RGBColor(red: 0, green: 255, blue: 0),
        waitingColor: RGBColor(red: 255, green: 255, blue: 0)
    )

    public var vibration: VibrationSettings
    public var pollingInterval: PollingInterval
    public var thinkingColor: RGBColor
    public var completedColor: RGBColor
    public var waitingColor: RGBColor

    public init(
        vibration: VibrationSettings,
        pollingInterval: PollingInterval = .efficient,
        thinkingColor: RGBColor,
        completedColor: RGBColor,
        waitingColor: RGBColor
    ) {
        self.vibration = vibration
        self.pollingInterval = pollingInterval
        self.thinkingColor = thinkingColor
        self.completedColor = completedColor
        self.waitingColor = waitingColor
    }

    public func color(for state: AgentState) -> RGBColor {
        switch state {
        case .idle:
            .off
        case .thinking:
            thinkingColor
        case .completed:
            completedColor
        case .waiting:
            waitingColor
        }
    }
}

public struct LightTransitionState: Equatable, Sendable {
    public var previousColor: RGBColor
    public var rumbleUntil: TimeInterval

    public init(previousColor: RGBColor = .off, rumbleUntil: TimeInterval = 0) {
        self.previousColor = previousColor
        self.rumbleUntil = rumbleUntil
    }
}

extension String {
    fileprivate func trimmingPrefix(_ prefix: String) -> String {
        hasPrefix(prefix) ? String(dropFirst(prefix.count)) : self
    }
}
