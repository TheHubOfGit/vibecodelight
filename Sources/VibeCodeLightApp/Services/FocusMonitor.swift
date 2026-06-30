import AppKit

struct FocusMonitor {
    static let targetApps: Set<String> = [
        "Google Chrome",
        "Safari",
        "Firefox",
        "Microsoft Edge",
        "Cursor",
        "Visual Studio Code",
        "Electron",
        "Antigravity",
        "Brave Browser",
        "Opera",
        "Codex"
    ]

    func frontmostAppName() -> String? {
        NSWorkspace.shared.frontmostApplication?.localizedName
    }
}
