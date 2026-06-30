import Foundation

public protocol LightOutput: AnyObject {
    var deviceCount: Int { get }
    func reconnect()
    func write(report: [UInt8])
    func turnOff()
}

public final class LightCoordinator {
    public private(set) var state: AgentState = .idle
    public private(set) var manuallyCleared = false
    public private(set) var completedTime: TimeInterval = 0
    private var transition = LightTransitionState()
    private var reportDeduplicator = ReportDeduplicator()
    private var targetAppLostFocusSinceCompletion = false
    private weak var output: LightOutput?

    public init(output: LightOutput?) {
        self.output = output
    }

    public func update(state: AgentState, preferences: LightPreferences, now: TimeInterval = Date().timeIntervalSince1970) {
        let vibrationTargetStates: Set<AgentState> = [.completed, .waiting]
        let shouldStartVibration = self.state == .thinking && vibrationTargetStates.contains(state)
        let shouldCancelVibration = !vibrationTargetStates.contains(state)
        if state != self.state {
            manuallyCleared = false
            if state == .completed || state == .waiting {
                completedTime = now
            }
            targetAppLostFocusSinceCompletion = false
        }
        self.state = state
        writeCurrentColor(
            preferences: preferences,
            now: now,
            startVibration: shouldStartVibration,
            cancelVibration: shouldCancelVibration
        )
    }

    public func clear(preferences: LightPreferences, now: TimeInterval = Date().timeIntervalSince1970) {
        manuallyCleared = true
        targetAppLostFocusSinceCompletion = false
        writeCurrentColor(preferences: preferences, now: now, startVibration: false, continueVibration: false, cancelVibration: true)
    }

    public func autoClearIfNeeded(frontmostApp: String?, targetApps: Set<String>, preferences: LightPreferences, now: TimeInterval) {
        guard state == .completed, !manuallyCleared else {
            return
        }
        guard let frontmostApp, targetApps.contains(frontmostApp) else {
            targetAppLostFocusSinceCompletion = true
            return
        }
        guard targetAppLostFocusSinceCompletion else {
            return
        }
        if now - completedTime > 3.0 {
            clear(preferences: preferences, now: now)
        }
    }

    public func reconnect(preferences: LightPreferences, now: TimeInterval = Date().timeIntervalSince1970) {
        output?.reconnect()
        reportDeduplicator.reset()
        writeCurrentColor(preferences: preferences, now: now, startVibration: false)
    }

    public func refresh(preferences: LightPreferences, now: TimeInterval = Date().timeIntervalSince1970) {
        writeCurrentColor(preferences: preferences, now: now, startVibration: false)
    }

    public func nextRumbleOffTime(preferences: LightPreferences, now: TimeInterval = Date().timeIntervalSince1970) -> TimeInterval? {
        guard preferences.vibration.enabled, now < transition.rumbleUntil else {
            return nil
        }
        return transition.rumbleUntil
    }

    public func turnOff() {
        output?.turnOff()
    }

    private func writeCurrentColor(preferences: LightPreferences, now: TimeInterval) {
        writeCurrentColor(preferences: preferences, now: now, startVibration: false)
    }

    private func writeCurrentColor(
        preferences: LightPreferences,
        now: TimeInterval,
        startVibration: Bool,
        continueVibration: Bool = true,
        cancelVibration: Bool = false
    ) {
        let color = manuallyCleared ? .off : preferences.color(for: state)
        let report = StatusReportBuilder.makeStatusReport(
            color: color,
            now: now,
            transition: &transition,
            vibration: preferences.vibration,
            startVibrationOnColorChange: startVibration,
            continueExistingVibration: continueVibration,
            cancelExistingVibration: cancelVibration
        )
        guard reportDeduplicator.shouldWrite(report) else { return }
        output?.write(report: report)
    }
}
