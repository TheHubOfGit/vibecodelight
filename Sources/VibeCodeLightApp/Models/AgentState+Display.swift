import VibeCodeLightCore

extension AgentState {
    var displayName: String {
        switch self {
        case .idle:
            "Idle"
        case .thinking:
            "Thinking"
        case .completed:
            "Completed"
        case .waiting:
            "Waiting"
        }
    }

    var systemImage: String {
        switch self {
        case .idle:
            "lightbulb"
        case .thinking:
            "lightbulb.max.fill"
        case .completed:
            "checkmark.circle.fill"
        case .waiting:
            "exclamationmark.circle.fill"
        }
    }
}
