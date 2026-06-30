import Combine
import Foundation
import VibeCodeLightCore

@MainActor
final class UserDefaultsPreferencesStore: ObservableObject {
    @Published var preferences: LightPreferences {
        didSet {
            save()
        }
    }

    private let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        preferences = Self.load(from: defaults)
    }

    func resetColors() {
        preferences.thinkingColor = LightPreferences.defaults.thinkingColor
        preferences.completedColor = LightPreferences.defaults.completedColor
        preferences.waitingColor = LightPreferences.defaults.waitingColor
    }

    private func save() {
        defaults.set(preferences.vibration.enabled, forKey: Keys.vibrationEnabled)
        defaults.set(preferences.vibration.durationSeconds, forKey: Keys.vibrationDuration)
        defaults.set(preferences.pollingInterval.seconds, forKey: Keys.pollingInterval)
        defaults.set(preferences.thinkingColor.hexString, forKey: Keys.thinkingColor)
        defaults.set(preferences.completedColor.hexString, forKey: Keys.completedColor)
        defaults.set(preferences.waitingColor.hexString, forKey: Keys.waitingColor)
    }

    private static func load(from defaults: UserDefaults) -> LightPreferences {
        let base = LightPreferences.defaults
        let duration = defaults.object(forKey: Keys.vibrationDuration) as? Double ?? base.vibration.durationSeconds
        let pollingSeconds = defaults.object(forKey: Keys.pollingInterval) as? Double ?? base.pollingInterval.seconds
        return LightPreferences(
            vibration: VibrationSettings(
                enabled: defaults.object(forKey: Keys.vibrationEnabled) as? Bool ?? base.vibration.enabled,
                durationSeconds: min(1.0, max(0.05, duration))
            ),
            pollingInterval: PollingInterval(seconds: pollingSeconds),
            thinkingColor: color(forKey: Keys.thinkingColor, defaults: defaults, fallback: base.thinkingColor),
            completedColor: color(forKey: Keys.completedColor, defaults: defaults, fallback: base.completedColor),
            waitingColor: color(forKey: Keys.waitingColor, defaults: defaults, fallback: base.waitingColor)
        )
    }

    private static func color(forKey key: String, defaults: UserDefaults, fallback: RGBColor) -> RGBColor {
        guard let stored = defaults.string(forKey: key),
              let color = try? RGBColor(hexString: stored) else {
            return fallback
        }
        return color
    }

    private enum Keys {
        static let vibrationEnabled = "vibration.enabled"
        static let vibrationDuration = "vibration.durationSeconds"
        static let pollingInterval = "monitor.pollingIntervalSeconds"
        static let thinkingColor = "color.thinking"
        static let completedColor = "color.completed"
        static let waitingColor = "color.waiting"
    }
}
