import SwiftUI

/// Capture the native panel, without a screen recording permission or any desktop pixels.
@MainActor enum Capture {
    static func run(_ args: [String]) async {
        do {
            let live = args.first != "--capture"
            let source = SimulatedBridge()
            var focus = source.lights[0].id
            if live {
                guard let address = Settings.address, let key = try Credentials.load(address.id, migrate: false)
                else { throw HueError.unauthorized }
                let bridge = Bridge(address: address, key: key)
                source.lights = try await bridge.fetch()
                if args.first == "--dump-menu" {
                    for light in source.lights {
                        print(light.id == Settings.shortcut ? "✓" : " ", light.name, light.status)
                    }
                    exit(0)
                }
                guard let saved = Settings.shortcut, source.lights.contains(where: { $0.id == saved }) else {
                    throw HueError.missing
                }
                if saved.kind == .light {
                    let current = try await bridge.light(saved)
                    guard current.id == saved else { throw HueError.invalid }
                    print("Verified direct light read")
                }
                focus = saved
                // Preserve capabilities, levels and reachability. Never export the user's room or light names.
                var index = 0
                for i in source.lights.indices {
                    let item = source.lights[i]
                    if item.id == saved { source.lights[i].name = item.id.kind == .light ? "Desk lamp" : "Office" }
                    else {
                        index += 1
                        source.lights[i].name = item.id.kind == .light ? "Light \(index)" : "Room \(index)"
                    }
                }
            }
            guard args.count == 2 else { exit(64) }
            let dir = URL(fileURLWithPath: args[1], isDirectory: true)
            try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
            let model = Controller(simulation: source)
            model.pin(focus)
            await model.reload()
            func shot(_ name: String, dark: Bool = false) async throws {
                let view = Panel(model: model, interactive: false)
                    .environment(\.colorScheme, dark ? .dark : .light)
                let renderer = ImageRenderer(content: view)
                renderer.scale = 2
                guard let image = renderer.cgImage,
                      let space = CGColorSpace(name: CGColorSpace.sRGB),
                      let canvas = CGContext(data: nil, width: image.width, height: image.height,
                          bitsPerComponent: 8, bytesPerRow: 0, space: space,
                          bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { throw HueError.invalid }
                canvas.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
                guard let export = canvas.makeImage() else { throw HueError.invalid }
                let bitmap = NSBitmapImageRep(cgImage: export)
                guard let png = bitmap.representation(using: .png, properties: [:]) else { throw HueError.invalid }
                try png.write(to: dir.appendingPathComponent(name + ".png"), options: .atomic)
                print("Captured \(name) at \(bitmap.pixelsWide) × \(bitmap.pixelsHigh)")
            }
            if live {
                let hosted = NSHostingView(rootView: Panel(model: model, interactive: false))
                let window = NSWindow(contentRect: NSRect(origin: .zero, size: hosted.fittingSize),
                                      styleMask: .borderless, backing: .buffered, defer: false)
                window.isOpaque = false
                window.backgroundColor = .clear
                window.contentView = hosted
                try await Task.sleep(nanoseconds: 250_000_000)
                window.display()
                guard let bitmap = hosted.bitmapImageRepForCachingDisplay(in: hosted.bounds) else { exit(1) }
                hosted.cacheDisplay(in: hosted.bounds, to: bitmap)
                guard let png = bitmap.representation(using: .png, properties: [:]) else { exit(1) }
                try png.write(to: dir.appendingPathComponent("native.png"), options: .atomic)
                try await shot("live")
            } else {
                try await shot("day")
                try await shot("evening", dark: true)
                source.lights[0].on = false
                await model.reload()
                try await shot("off", dark: true)
                source.lights[0].apply(Patch(on: true, bri: 107, hue: 31857, sat: 254))
                await model.reload()
                model.showColours = true
                try await shot("colour", dark: true)
                model.select(source.lights[3].id)
                try await shot("room")
                model.select(focus)
                source.lights[0].reachable = false
                await model.reload()
                try await shot("unreachable")
                source.lights[0].reachable = true
                await model.reload()
                model.report(HueError.unreachable)
                try await shot("offline", dark: true)
                model.message = nil
                model.page = .settings
                try await shot("settings")
                model.page = .setup
                try await shot("setup")
            }
            exit(0)
        } catch {
            print((error as? HueError)?.localizedDescription ?? "Couldn’t export the panel.")
            exit(1)
        }
    }
}
