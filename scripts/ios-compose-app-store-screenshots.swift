#!/usr/bin/env swift
import AppKit

// Captures are native, light appearance, iPhone 17 Pro Max. Keep the widget intact.
let input = URL(fileURLWithPath: CommandLine.arguments[1])
let output = URL(fileURLWithPath: CommandLine.arguments[2])
try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)

func load(_ name: String) -> CGImage {
    guard let image = NSImage(contentsOf: input.appendingPathComponent(name))?
        .cgImage(forProposedRect: nil, context: nil, hints: nil) else {
        fatalError("Missing capture \(name). See design-qa.md.")
    }
    return image
}

let photo = load("wallpaper.jpg")
let styles = load("look.png")
let colors = load("wall.png")
for capture in [styles, colors] {
    precondition(capture.width == 1320 && capture.height == 2868)
}

let english = CommandLine.arguments.dropFirst(3).first == "en-US"
let panels = [
    ("01-widget", english ? "Style your barcode" : "裝飾你的載具", "", NSColor(srgbRed: 0.90, green: 0.94, blue: 0.93, alpha: 1)),
    ("02-wallpaper", english ? "One wallpaper" : "一張桌布", english ? "Three palettes" : "三組配色", NSColor(srgbRed: 0.94, green: 0.93, blue: 0.89, alpha: 1)),
    ("03-styles", english ? "Same colors" : "同一組配色", english ? "Different styles" : "換個樣式", NSColor(srgbRed: 0.87, green: 0.92, blue: 0.96, alpha: 1)),
]
for (index, panel) in panels.enumerated() {
    let context = CGContext(data: nil, width: 1284, height: 2778, bitsPerComponent: 8,
                            bytesPerRow: 0, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue)!
    NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
    context.interpolationQuality = .high
    context.setFillColor(panel.3.cgColor)
    context.fill(CGRect(x: 0, y: 0, width: 1284, height: 2778))
    let ink = NSColor(srgbRed: 0.10, green: 0.19, blue: 0.21, alpha: 1)
    func headline(_ line: String, at y: CGFloat) {
        let text = NSAttributedString(string: line, attributes: [
            .font: NSFont.systemFont(ofSize: english ? (index == 0 ? 116 : 124) : 132, weight: .bold), .foregroundColor: ink,
        ])
        text.draw(at: CGPoint(x: (1284 - text.size().width) / 2, y: y))
    }
    headline(panel.1, at: panel.2.isEmpty ? 2418 : 2500)
    if !panel.2.isEmpty { headline(panel.2, at: 2336) }
    func rounded(_ image: CGImage, _ rect: CGRect, radius: CGFloat) {
        let path = CGPath(roundedRect: rect, cornerWidth: radius, cornerHeight: radius, transform: nil)
        context.saveGState()
        context.setShadow(offset: CGSize(width: 0, height: -16), blur: 48, color: ink.withAlphaComponent(0.24).cgColor)
        context.addPath(path)
        context.setFillColor(ink.cgColor)
        context.fillPath()
        context.restoreGState()
        context.saveGState()
        context.addPath(path)
        context.clip()
        context.draw(image, in: rect)
        context.restoreGState()
    }
    if index == 0 {
        let width = 2224 * CGFloat(photo.width) / CGFloat(photo.height)
        context.draw(photo, in: CGRect(x: (1284 - width) / 2, y: 0, width: width, height: 2224))
        let widget = styles.cropping(to: CGRect(x: 176, y: 402, width: 968, height: 456))!
        rounded(widget, CGRect(x: 72, y: 1512, width: 1140, height: 537), radius: 60)
    } else {
        let height = 1024 * CGFloat(styles.height) / CGFloat(styles.width)
        rounded(index == 1 ? colors : styles, CGRect(x: 130, y: 48, width: 1024, height: height), radius: 128)
    }
    let png = NSBitmapImageRep(cgImage: context.makeImage()!)
    try png.representation(using: .png, properties: [:])!.write(to: output.appendingPathComponent(panel.0 + ".png"))
}
