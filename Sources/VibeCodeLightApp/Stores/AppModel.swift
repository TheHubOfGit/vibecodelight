import AppKit
import Combine
import Foundation
import VibeCodeLightCore

@MainActor
final class AppModel: ObservableObject {
    @Published private(set) var state: AgentState = .idle
    @Published private(set) var sessionDescription = "Waiting for session logs"
    @Published private(set) var deviceCount = 0
    @Published private(set) var lastUpdated = Date()

    let preferencesStore: UserDefaultsPreferencesStore

    private let motionController: MotionControllerService
    private let coordinator: LightCoordinator
    private let sessionMonitor: SessionLogMonitor
    private let focusMonitor = FocusMonitor()
    private var timer: Timer?
    private var rumbleOffTimer: Timer?
    private var activePollingInterval: PollingInterval
    private var cancellables = Set<AnyCancellable>()

    init(
        preferencesStore: UserDefaultsPreferencesStore = UserDefaultsPreferencesStore(),
        motionController: MotionControllerService = MotionControllerService(),
        sessionMonitor: SessionLogMonitor = SessionLogMonitor()
    ) {
        self.preferencesStore = preferencesStore
        self.motionController = motionController
        coordinator = LightCoordinator(output: motionController)
        self.sessionMonitor = sessionMonitor
        activePollingInterval = preferencesStore.preferences.pollingInterval
        deviceCount = motionController.deviceCount

        preferencesStore.$preferences
            .sink { [weak self] preferences in
                self?.preferencesDidChange(preferences)
            }
            .store(in: &cancellables)

        NotificationCenter.default.addObserver(
            forName: NSApplication.willTerminateNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.shutdown()
            }
        }

        start()
    }

    func start() {
        timer?.invalidate()
        activePollingInterval = preferencesStore.preferences.pollingInterval
        timer = Timer.scheduledTimer(withTimeInterval: activePollingInterval.seconds, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.tick()
            }
        }
    }

    func clear() {
        coordinator.clear(preferences: preferencesStore.preferences)
        scheduleRumbleOffIfNeeded(now: Date().timeIntervalSince1970)
        state = .idle
        lastUpdated = Date()
    }

    func reconnect() {
        coordinator.reconnect(preferences: preferencesStore.preferences)
        scheduleRumbleOffIfNeeded(now: Date().timeIntervalSince1970)
        deviceCount = motionController.deviceCount
    }

    func resetColors() {
        preferencesStore.resetColors()
    }

    func quit() {
        shutdown()
        NSApplication.shared.terminate(nil)
    }

    func shutdown() {
        timer?.invalidate()
        timer = nil
        rumbleOffTimer?.invalidate()
        rumbleOffTimer = nil
        coordinator.turnOff()
    }

    private func tick() {
        let now = Date().timeIntervalSince1970
        if let result = sessionMonitor.poll(now: now) {
            state = result.state
            sessionDescription = result.session.map(sessionDisplayName) ?? "Waiting for session logs"
            coordinator.update(state: result.state, preferences: preferencesStore.preferences, now: now)
            scheduleRumbleOffIfNeeded(now: now)
            lastUpdated = Date()
        } else {
            coordinator.autoClearIfNeeded(
                frontmostApp: focusMonitor.frontmostAppName(),
                targetApps: FocusMonitor.targetApps,
                preferences: preferencesStore.preferences,
                now: now
            )
            scheduleRumbleOffIfNeeded(now: now)
        }
        updateDeviceCountIfNeeded()
    }

    private func preferencesDidChange(_ preferences: LightPreferences) {
        writeCurrentState(preferences: preferences)
        if preferences.pollingInterval != activePollingInterval {
            start()
        }
    }

    private func writeCurrentState(preferences: LightPreferences) {
        coordinator.update(state: state, preferences: preferences)
        scheduleRumbleOffIfNeeded(now: Date().timeIntervalSince1970)
    }

    private func updateDeviceCountIfNeeded() {
        let latestDeviceCount = motionController.deviceCount
        if latestDeviceCount != deviceCount {
            deviceCount = latestDeviceCount
        }
    }

    private func scheduleRumbleOffIfNeeded(now: TimeInterval) {
        rumbleOffTimer?.invalidate()
        guard let deadline = coordinator.nextRumbleOffTime(preferences: preferencesStore.preferences, now: now) else {
            rumbleOffTimer = nil
            return
        }
        let delay = max(0.01, deadline - now)
        rumbleOffTimer = Timer.scheduledTimer(withTimeInterval: delay, repeats: false) { [weak self] _ in
            Task { @MainActor in
                guard let self else { return }
                let now = Date().timeIntervalSince1970
                self.coordinator.refresh(preferences: self.preferencesStore.preferences, now: now)
                self.scheduleRumbleOffIfNeeded(now: now)
            }
        }
    }

    private func sessionDisplayName(_ session: SessionLog) -> String {
        switch session.mode {
        case .antigravity:
            "Antigravity: \(session.url.deletingLastPathComponent().lastPathComponent)"
        case .codex:
            "Codex: \(session.url.lastPathComponent)"
        }
    }
}
