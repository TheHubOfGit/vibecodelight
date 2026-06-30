import AppKit
import SwiftUI
import VibeCodeLightCore

extension VibeCodeLightCore.RGBColor {
    var swiftUIColor: Color {
        Color(
            red: Double(red) / 255.0,
            green: Double(green) / 255.0,
            blue: Double(blue) / 255.0
        )
    }

    init(color: Color) {
        let nsColor = NSColor(color)
        let rgb = nsColor.usingColorSpace(.deviceRGB) ?? nsColor
        self.init(
            red: UInt8(max(0, min(255, Int(round(rgb.redComponent * 255))))),
            green: UInt8(max(0, min(255, Int(round(rgb.greenComponent * 255))))),
            blue: UInt8(max(0, min(255, Int(round(rgb.blueComponent * 255)))))
        )
    }
}
