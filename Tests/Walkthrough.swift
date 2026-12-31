import SwiftUI

/// Optional portfolio export. Feed the same AppKit events as the integration suite, then
/// draw the resulting SwiftUI state at 2x. The illustrated cursor never moves the system mouse.
@MainActor final class Walkthrough {
    private let harness = PanelTests()
    private var point = CGPoint(x: 214, y: 134)
    private var number = 0
    private var chapter = 0

    private func frame(pressed: Bool = false) throws {
        let view = Frame(model: harness.model, point: point, pressed: pressed, chapter: chapter)
        let renderer = ImageRenderer(content: view.environment(\.colorScheme, .light))
        renderer.scale = 2
        guard let image = renderer.cgImage,
              let bytes = NSBitmapImageRep(cgImage: image).representation(using: .jpeg, properties: [.compressionFactor: 0.96])
        else { exit(1) }
        try FileHandle.standardOutput.write(contentsOf: bytes)
        number += 1
    }

    private func hold(_ count: Int, pressed: Bool = false) throws {
        for _ in 0..<count { try frame(pressed: pressed) }
    }

    private func move(_ x: CGFloat, _ y: CGFloat, steps: Int = 15, drag: Bool = false) async throws {
        guard steps > 0 else { return }
        let start = point
        for i in 1...steps {
            let t = Double(i) / Double(steps)
            let u = t * t * (3 - 2 * t)
            point.x = start.x + (x - start.x) * u
            point.y = start.y + (y - start.y) * u - (drag ? 0 : 6 * sin(.pi * u))
            if drag {
                harness.mouse(.leftMouseDragged, point.x, point.y)
                try await Task.sleep(nanoseconds: 8_000_000)
            }
            try frame(pressed: drag)
        }
    }

    private func click(_ x: CGFloat, _ y: CGFloat, travel: Int = 15) async throws {
        try await move(x, y, steps: travel)
        try hold(3)
        harness.mouse(.leftMouseDown, x, y)
        try hold(3, pressed: true)
        harness.mouse(.leftMouseUp, x, y)
        try await harness.settle()
        try hold(9)
    }

    func run() async throws {
        await harness.model.reload()
        try await harness.settle()
        try hold(20)
        try await click(310, 72)
        Tests.check(!harness.bridge.lights[0].on, "film off")
        try hold(12)
        try await click(310, 72, travel: 0)
        Tests.check(harness.bridge.lights[0].on, "film on")
        try hold(10)
        chapter = 1
        try await move(273, 120)
        harness.mouse(.leftMouseDown, 273, 120)
        try await move(214, 120, steps: 28, drag: true)
        harness.mouse(.leftMouseUp, 214, 120)
        try await harness.settle()
        Tests.check(harness.bridge.lights[0].percent == 39, "film brightness")
        try await move(214, 142, steps: 9)
        try hold(20)
        chapter = 2
        try await click(112, 213)
        try await click(199, 250)
        Tests.check(harness.bridge.lights[0].hue == 31857, "film teal")
        try await move(212, 275, steps: 8)
        try hold(20)
        chapter = 3
        try await click(83, 388)
        try await click(277, 388)
        Tests.check(harness.model.pinned?.name == "Bookshelf", "film pin")
        try await move(244, 413, steps: 10)
        try hold(45)
        harness.window.orderOut(nil)
        FileHandle.standardError.write(Data("Rendered \(number) frames\n".utf8))
    }

    private struct Frame: View {
        @ObservedObject var model: Controller
        let point: CGPoint
        let pressed: Bool
        let chapter: Int
        let titles = ["Turn it off.\nTurn it back on.", "Dim the\ndesk lamp.", "Switch from\nwhite to teal.", "Pin the\nbookshelf."]
        let captions = ["The lamp remembers its colour and brightness.",
                        "The preview follows the slider from 72% to 39%.",
                        "Colour changes leave the brightness alone.",
                        "The next menu bar click will toggle the bookshelf light."]

        var body: some View {
            ZStack(alignment: .topLeading) {
                Color(red: 0.969, green: 0.957, blue: 0.928)
                VStack(alignment: .leading, spacing: 0) {
                    Label("Office Lamp", systemImage: "lamp.table.fill").font(.system(size: 17, weight: .semibold))
                    Spacer()
                    Text("0\(chapter + 1)   /   04").font(.system(size: 14, weight: .medium, design: .monospaced))
                        .foregroundStyle(Color(red: 0.68, green: 0.25, blue: 0.03))
                    Text(titles[chapter]).font(.system(size: 54, weight: .medium)).tracking(-2.4)
                        .lineSpacing(-4).padding(.vertical, 18)
                    Text(captions[chapter]).font(.system(size: 21)).foregroundStyle(.secondary)
                        .lineSpacing(3).frame(width: 340, alignment: .leading).fixedSize(horizontal: false, vertical: true)
                    Spacer()
                    Text("Native macOS panel   /   Simulated lights").font(.system(size: 14)).foregroundStyle(.secondary)
                }.frame(width: 440, height: 458, alignment: .leading).offset(x: 74, y: 59)
                Panel(model: model, interactive: false)
                    .shadow(color: .black.opacity(0.13), radius: 20, y: 12).offset(x: 574, y: 39)
                Image(nsImage: NSCursor.arrow.image).resizable()
                    .frame(width: NSCursor.arrow.image.size.width * 1.3, height: NSCursor.arrow.image.size.height * 1.3)
                    .scaleEffect(pressed ? 0.85 : 1, anchor: .topLeading)
                    .offset(x: point.x + 574 - NSCursor.arrow.hotSpot.x * 1.3,
                            y: point.y + 39 - NSCursor.arrow.hotSpot.y * 1.3)
            }.frame(width: 1024, height: 576)
        }
    }
}
