import AppKit

extension NSImage {
    static func trafficLightStatusIcon() -> NSImage {
        let size = NSSize(width: 16, height: 22)
        let image = NSImage(size: size, flipped: false) { _ in
            let dots: [(NSColor, CGFloat)] = [
                (.systemRed, 15),
                (.systemYellow, 8.5),
                (.systemGreen, 2)
            ]

            for (color, y) in dots {
                let rect = NSRect(x: 5, y: y, width: 6, height: 6)
                let path = NSBezierPath(ovalIn: rect)

                color.setFill()
                path.fill()
                NSColor.labelColor.withAlphaComponent(0.22).setStroke()
                path.lineWidth = 0.7
                path.stroke()
            }

            return true
        }
        image.isTemplate = false
        return image
    }
}
