import SwiftUI

struct TrafficLightStatusIcon: View {
    var body: some View {
        VStack(spacing: 2) {
            dot(color: .red)
            dot(color: .yellow)
            dot(color: .green)
        }
        .frame(width: 14, height: 22)
        .accessibilityHidden(true)
    }

    private func dot(color: Color) -> some View {
        Circle()
            .fill(color)
            .overlay {
                Circle()
                    .stroke(.primary.opacity(0.22), lineWidth: 0.6)
            }
            .frame(width: 5.5, height: 5.5)
    }
}
