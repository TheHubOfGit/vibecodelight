import AppKit
import Foundation

guard CommandLine.arguments.count == 2 else {
    FileHandle.standardError.write(Data("Usage: generate_app_icon.swift <output.icns>\n".utf8))
    exit(2)
}

let outputURL = URL(fileURLWithPath: CommandLine.arguments[1])
let fileManager = FileManager.default
let iconsetURL = fileManager.temporaryDirectory
    .appendingPathComponent("VibeCodeLight-\(UUID().uuidString).iconset", isDirectory: true)

try fileManager.createDirectory(at: iconsetURL, withIntermediateDirectories: true)
defer {
    try? fileManager.removeItem(at: iconsetURL)
}

let iconSpecs: [(name: String, pixels: CGFloat)] = [
    ("icon_16x16.png", 16),
    ("icon_16x16@2x.png", 32),
    ("icon_32x32.png", 32),
    ("icon_32x32@2x.png", 64),
    ("icon_128x128.png", 128),
    ("icon_128x128@2x.png", 256),
    ("icon_256x256.png", 256),
    ("icon_256x256@2x.png", 512),
    ("icon_512x512.png", 512),
    ("icon_512x512@2x.png", 1024)
]

func drawTrafficLightIcon(size: CGFloat) -> NSImage {
    let image = NSImage(size: NSSize(width: size, height: size), flipped: false) { rect in
        NSColor.clear.setFill()
        rect.fill()

        let dotDiameter = max(5, size * 0.24)
        let dotGap = max(2, size * 0.055)
        let totalHeight = dotDiameter * 3 + dotGap * 2
        let x = (size - dotDiameter) / 2
        let startY = (size - totalHeight) / 2
        let dots: [(NSColor, CGFloat)] = [
            (.systemGreen, startY),
            (.systemYellow, startY + dotDiameter + dotGap),
            (.systemRed, startY + (dotDiameter + dotGap) * 2)
        ]

        for (color, y) in dots {
            let shadowRect = NSRect(
                x: x - dotDiameter * 0.08,
                y: y - dotDiameter * 0.08,
                width: dotDiameter * 1.16,
                height: dotDiameter * 1.16
            )
            let shadowPath = NSBezierPath(ovalIn: shadowRect)
            NSColor.black.withAlphaComponent(0.16).setFill()
            shadowPath.fill()

            let dotRect = NSRect(x: x, y: y, width: dotDiameter, height: dotDiameter)
            let dotPath = NSBezierPath(ovalIn: dotRect)
            color.setFill()
            dotPath.fill()

            NSColor.black.withAlphaComponent(0.30).setStroke()
            dotPath.lineWidth = max(0.7, size * 0.018)
            dotPath.stroke()
        }

        return true
    }
    image.isTemplate = false
    return image
}

func writePNG(_ image: NSImage, to url: URL) throws {
    guard let tiffData = image.tiffRepresentation,
          let bitmap = NSBitmapImageRep(data: tiffData),
          let pngData = bitmap.representation(using: .png, properties: [:]) else {
        throw NSError(domain: "VibeCodeLightIcon", code: 1)
    }
    try pngData.write(to: url)
}

for spec in iconSpecs {
    try writePNG(
        drawTrafficLightIcon(size: spec.pixels),
        to: iconsetURL.appendingPathComponent(spec.name)
    )
}

try fileManager.createDirectory(at: outputURL.deletingLastPathComponent(), withIntermediateDirectories: true)
try? fileManager.removeItem(at: outputURL)

let process = Process()
process.executableURL = URL(fileURLWithPath: "/usr/bin/iconutil")
process.arguments = [
    "-c",
    "icns",
    iconsetURL.path,
    "-o",
    outputURL.path
]
try process.run()
process.waitUntilExit()

if process.terminationStatus != 0 {
    throw NSError(domain: "VibeCodeLightIcon", code: Int(process.terminationStatus))
}
