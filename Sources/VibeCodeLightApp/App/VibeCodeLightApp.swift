import SwiftUI

@main
struct VibeCodeLightApp: App {
    @StateObject private var model = AppModel()

    var body: some Scene {
        MenuBarExtra {
            MenuBarView(model: model)
        } label: {
            Image(nsImage: .trafficLightStatusIcon())
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: 16, height: 22)
                .accessibilityLabel("VibeCode Light")
        }
        .menuBarExtraStyle(.window)
    }
}
