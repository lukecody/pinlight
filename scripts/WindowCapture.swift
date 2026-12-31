import SwiftUI

/// Capture only this process's simulated panel. No access to any other windows or Hue bridge.
@main @MainActor struct WindowCapture {
    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        Task {
            do {
                try await exportPanel()
                exit(0)
            } catch {
                print("Window capture failed", error)
                exit(1)
            }
        }
        app.run()
    }

    static func exportPanel() async throws {
        let bridge = SimulatedBridge()
        let model = Controller(simulation: bridge)
        model.pin(bridge.lights[0].id)
        await model.reload()
        let panel = LampWindow(model: model)
        panel.level = .normal
        panel.ignoresMouseEvents = true
        panel.center()
        panel.orderBack(nil)
        defer { panel.orderOut(nil) }
        try await Task.sleep(nanoseconds: 550_000_000)
        panel.display()
        let number = panel.windowNumber
        guard number > 0 else { throw CocoaError(.fileReadUnknown) }
        for (name, mode) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
            panel.appearance = NSAppearance(named: mode)
            try await Task.sleep(nanoseconds: 280_000_000)
            guard let image = CGWindowListCreateImage(.null, .optionIncludingWindow, CGWindowID(number),
                                                      [.boundsIgnoreFraming, .bestResolution]),
                  let png = NSBitmapImageRep(cgImage: image).representation(using: .png, properties: [:])
            else { throw CocoaError(.fileReadUnknown) }
            let file = URL(fileURLWithPath: "build/visual-" + name + ".png")
            try png.write(to: file, options: .atomic)
            print("Captured", file.lastPathComponent, image.width, image.height)
        }
    }
}
