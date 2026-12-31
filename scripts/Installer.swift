import AppKit

// Finder positions the app and Applications alias on either side of this arrow.
let size = NSSize(width: 640, height: 360)
let canvas = NSImage(size: size)
canvas.lockFocus()
NSGradient(starting: NSColor(srgbRed: 1, green: 0.93, blue: 0.83, alpha: 1),
           ending: NSColor(srgbRed: 1, green: 0.99, blue: 0.97, alpha: 1))!
    .draw(in: NSRect(origin: .zero, size: size), angle: 85)
func label(_ text: String, _ y: CGFloat, _ font: NSFont) {
    let line = NSAttributedString(string: text, attributes: [
        .font: font, .foregroundColor: NSColor(srgbRed: 0.25, green: 0.16, blue: 0.11, alpha: 1)
    ])
    line.draw(at: NSPoint(x: (size.width - line.size().width) / 2, y: y))
}
label("Office Lamp", 290, .systemFont(ofSize: 27, weight: .semibold))
label("Drag Office Lamp to Applications", 263, .systemFont(ofSize: 16))
let arrow = NSBezierPath()
arrow.move(to: .init(x: 282, y: 180))
arrow.line(to: .init(x: 358, y: 180))
arrow.move(to: .init(x: 345, y: 193))
arrow.line(to: .init(x: 358, y: 180))
arrow.line(to: .init(x: 345, y: 167))
arrow.lineCapStyle = .round
arrow.lineJoinStyle = .round
arrow.lineWidth = 2
NSColor(srgbRed: 0.73, green: 0.31, blue: 0.07, alpha: 1).setStroke()
arrow.stroke()
label("Open the app, then look for the bulb in your menu bar.", 37, .systemFont(ofSize: 14))
canvas.unlockFocus()
let bitmap = NSBitmapImageRep(data: canvas.tiffRepresentation!)!
try bitmap.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: "build/installer.png"))
