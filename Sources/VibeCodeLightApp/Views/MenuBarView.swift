import SwiftUI
import VibeCodeLightCore

typealias VibeRGBColor = VibeCodeLightCore.RGBColor

struct MenuBarView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            header
            Divider()
            controls
            Divider()
            colors
            Divider()
            actions
        }
        .padding(16)
        .frame(width: 320)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                TrafficLightStatusIcon()
                Text(model.state.displayName)
                    .font(.headline)
                Spacer()
                Text(model.deviceCount == 1 ? "1 controller" : "\(model.deviceCount) controllers")
                    .foregroundStyle(.secondary)
                    .font(.caption)
            }

            Text(model.sessionDescription)
                .foregroundStyle(.secondary)
                .font(.caption)
                .lineLimit(1)
                .truncationMode(.middle)
        }
    }

    private var controls: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker("Polling", selection: pollingInterval) {
                ForEach(PollingInterval.allCases, id: \.self) { interval in
                    Text(interval.label).tag(interval)
                }
            }
            .pickerStyle(.menu)

            Toggle("Vibration", isOn: vibrationEnabled)

            if model.preferencesStore.preferences.vibration.enabled {
                HStack {
                    Text("Length")
                    Slider(value: vibrationDuration, in: 0.05...1.0, step: 0.05)
                    Text(model.preferencesStore.preferences.vibration.durationSeconds, format: .number.precision(.fractionLength(2)))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .frame(width: 38, alignment: .trailing)
                }
            }
        }
    }

    private var colors: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("State Colors")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            ColorPicker("Thinking", selection: thinkingColor, supportsOpacity: false)
            ColorPicker("Completed", selection: completedColor, supportsOpacity: false)
            ColorPicker("Waiting", selection: waitingColor, supportsOpacity: false)
        }
    }

    private var actions: some View {
        HStack {
            Button("Clear") {
                model.clear()
            }
            Button("Reconnect") {
                model.reconnect()
            }
            Button("Reset Colors") {
                model.resetColors()
            }
            Spacer()
            Button("Quit") {
                model.quit()
            }
            .keyboardShortcut("q")
        }
    }

    private var vibrationEnabled: Binding<Bool> {
        Binding(
            get: { model.preferencesStore.preferences.vibration.enabled },
            set: { model.preferencesStore.preferences.vibration.enabled = $0 }
        )
    }

    private var vibrationDuration: Binding<Double> {
        Binding(
            get: { model.preferencesStore.preferences.vibration.durationSeconds },
            set: { model.preferencesStore.preferences.vibration.durationSeconds = $0 }
        )
    }

    private var pollingInterval: Binding<PollingInterval> {
        Binding(
            get: { model.preferencesStore.preferences.pollingInterval },
            set: { model.preferencesStore.preferences.pollingInterval = $0 }
        )
    }

    private var thinkingColor: Binding<Color> {
        colorBinding(
            get: { model.preferencesStore.preferences.thinkingColor },
            set: { model.preferencesStore.preferences.thinkingColor = $0 }
        )
    }

    private var completedColor: Binding<Color> {
        colorBinding(
            get: { model.preferencesStore.preferences.completedColor },
            set: { model.preferencesStore.preferences.completedColor = $0 }
        )
    }

    private var waitingColor: Binding<Color> {
        colorBinding(
            get: { model.preferencesStore.preferences.waitingColor },
            set: { model.preferencesStore.preferences.waitingColor = $0 }
        )
    }

    private func colorBinding(get: @escaping () -> VibeRGBColor, set: @escaping (VibeRGBColor) -> Void) -> Binding<Color> {
        Binding(
            get: { get().swiftUIColor },
            set: { set(VibeRGBColor(color: $0)) }
        )
    }
}
