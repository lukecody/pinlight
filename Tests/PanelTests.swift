import SwiftUI

/// Drive AppKit directly. No global mouse events, accessibility permission, desktop capture or network.
@MainActor final class PanelTests {
    let bridge = SimulatedBridge()
    let model: Controller
    let host: NSHostingController<Panel>
    let window: NSWindow
    let output = URL(fileURLWithPath: "build/interactions")
    var sequence = 0

    init() {
        model = Controller(simulation: bridge)
        model.pin(bridge.lights[0].id)
        host = NSHostingController(rootView: Panel(model: model))
        host.sizingOptions = [.preferredContentSize]
        window = NSWindow(contentViewController: host)
        window.setFrameOrigin(NSPoint(x: -10000, y: -10000))
        window.alphaValue = 0
        window.ignoresMouseEvents = true
        window.orderBack(nil)
    }

    func capture(_ name: String) throws {
        window.display()
        let view = host.view
        guard let bitmap = view.bitmapImageRepForCachingDisplay(in: view.bounds) else { exit(1) }
        view.cacheDisplay(in: view.bounds, to: bitmap)
        guard let data = bitmap.representation(using: .png, properties: [:]) else { exit(1) }
        sequence += 1
        try data.write(to: output.appendingPathComponent("\(sequence)-\(name).png"))
    }

    func mouse(_ kind: NSEvent.EventType, _ x: CGFloat, _ y: CGFloat) {
        let loc = host.view.convert(NSPoint(x: x, y: y), to: nil)
        guard let event = NSEvent.mouseEvent(with: kind, location: loc, modifierFlags: [],
            timestamp: ProcessInfo.processInfo.systemUptime, windowNumber: window.windowNumber,
            context: nil, eventNumber: 1, clickCount: 1, pressure: 1) else { exit(1) }
        window.sendEvent(event)
    }

    func settle() async throws {
        try await Task.sleep(nanoseconds: 250_000_000)
        window.setContentSize(host.view.fittingSize)
        window.display()
    }

    func click(_ x: CGFloat, _ y: CGFloat) async throws {
        mouse(.leftMouseDown, x, y)
        mouse(.leftMouseUp, x, y)
        try await settle()
    }

    func run() async throws {
        defer { window.orderOut(nil) }
        try FileManager.default.createDirectory(at: output, withIntermediateDirectories: true)
        await model.reload()
        try await settle()
        Tests.check([Lamp.off, Lamp.warm, Lamp.daylight].allSatisfy { $0.size == NSSize(width: 400, height: 720) }, "portfolio lamp renders")
        try capture("start")
        Tests.check(host.preferredContentSize.width == 360, "popover intrinsic size")
        try await click(310, 72)
        Tests.check(!bridge.lights[0].on, "power button")
        try capture("off")
        try await click(64, 110)
        Tests.check(bridge.lights[0].on && bridge.lights[0].percent == 72, "power restores level")
        mouse(.leftMouseDown, 273, 120)
        for x in stride(from: 273, through: 214, by: -2) {
            mouse(.leftMouseDragged, CGFloat(x), 120)
            try await Task.sleep(nanoseconds: 6_000_000)
        }
        mouse(.leftMouseUp, 214, 120)
        try await settle()
        print("Dragged to", bridge.lights[0].percent ?? 0)
        Tests.check((34...43).contains(bridge.lights[0].percent ?? 0), "drag dimmer")
        try capture("dimmed")
        try await click(112, 213)
        Tests.check(model.showColours, "colours tab")
        try await click(199, 250)
        Tests.check(bridge.lights[0].mode == "hs" && bridge.lights[0].hue == 31857, "teal")
        try capture("teal")
        try await click(48, 213)
        Tests.check(!model.showColours, "whites tab")
        try await click(46, 250)
        Tests.check(bridge.lights[0].ct == 500 && bridge.lights[0].mode == "ct", "candlelight")
        try capture("candlelight")
        try await click(337, 169)
        Tests.check(bridge.lights[0].ct == 153 && bridge.lights[0].percent == 39, "cool end of temperature lens")
        try await click(129, 169)
        Tests.check(bridge.lights[0].ct == 500, "warm end of temperature lens")
        try await click(125, 120)
        Tests.check(!bridge.lights[0].on && bridge.lights[0].percent == 39, "zero switches off without losing brightness")
        try await click(310, 72)
        Tests.check(bridge.lights[0].on && bridge.lights[0].percent == 39, "restore after zero")
        try await click(83, 388)
        Tests.check(model.selected?.name == "Bookshelf" && model.pinned?.name == "Desk lamp", "select without repinning")
        try await click(277, 388)
        Tests.check(model.pinned?.name == "Bookshelf", "pin row")
        try capture("repinned")
        try await click(277, 388)
        Tests.check(model.shortcut == nil, "unpin with the same icon")
        try await click(277, 388)
        try await click(314, 432)
        Tests.check(bridge.lights[2].on, "row toggle")
        let before = host.view.fittingSize
        try await click(126, 300)
        Tests.check(host.view.fittingSize == before && model.selected?.name == "Bookshelf", "tabs keep size and focus")
        Tests.check(model.section == .group, "rooms tab")
        try await click(76, 344)
        Tests.check(model.selected?.name == "Studio", "choose group")
        try capture("group")
        try await click(310, 72)
        Tests.check(bridge.lights.allSatisfy { !$0.on }, "group power")
        try await click(326, 28)
        Tests.check(model.page == .settings && host.preferredContentSize.height < 390, "settings and resizing")
        try await click(27, 27)
        Tests.check(model.page == .lights, "back to controls")

        bridge.lights[0].name = String(repeating: "An unusually long name ", count: 6)
        for index in 4...120 {
            bridge.lights.append(Light(id: Target(kind: .light, id: String(index)), name: "Light \(index)", on: false, bri: 125, ct: 300, hue: 0, sat: 0))
        }
        for index in 2...20 {
            bridge.lights.append(Light(id: Target(kind: .group, id: String(index)), name: "Zone \(index)", on: false))
        }
        await model.reload()
        model.select(bridge.lights[0].id)
        try await settle()
        Tests.check(host.view.fittingSize.width == 360 && host.view.fittingSize.height < 600, "large household")
        try capture("large-home")
        let large = host.view.fittingSize
        func findScroll(_ view: NSView) -> NSScrollView? {
            if let scroll = view as? NSScrollView { return scroll }
            for child in view.subviews { if let found = findScroll(child) { return found } }
            return nil
        }
        guard let scroll = findScroll(host.view), let document = scroll.documentView else {
            throw HueError.invalid
        }
        scroll.contentView.scroll(to: NSPoint(x: 0, y: document.bounds.height - scroll.contentView.bounds.height))
        scroll.reflectScrolledClipView(scroll.contentView)
        try await settle()
        // Scroll bars can overlay the content or reserve a separate gutter.
        // Use the actual clip rect and settle the lazy stack before hitting the row.
        if document.bounds.height - scroll.contentView.bounds.maxY > 1 {
            scroll.contentView.scroll(to: NSPoint(x: 0, y: document.bounds.height - scroll.contentView.bounds.height))
            scroll.reflectScrolledClipView(scroll.contentView)
            try await settle()
        }
        let viewport = host.view.convert(scroll.contentView.bounds, from: scroll.contentView)
        let bottom = viewport.maxY - 22
        try capture("bottom")
        try await click(viewport.maxX - 31, bottom)
        Tests.check(bridge.lights.first { $0.name == "Light 120" }?.on == true, "toggle last of 120 lights")
        try await click(viewport.maxX - 71, bottom)
        Tests.check(model.pinned?.name == "Light 120", "pin last of 120 lights")
        model.query = " light 120 "
        try await settle()
        Tests.check(model.visible.count == 1 && host.view.fittingSize == large, "local name search")
        try await click(83, 383)
        Tests.check(model.selected?.name == "Light 120", "select search result")
        model.query = "missing"
        try await settle()
        Tests.check(model.visible.isEmpty && host.view.fittingSize == large, "empty search stays stable")
        try await click(126, 300)
        Tests.check(model.query.isEmpty && model.visible.count == 20 && host.view.fittingSize == large, "search resets across tabs")
        model.query = "zone 20"
        try await settle()
        try await click(272, 383)
        Tests.check(model.pinned?.name == "Zone 20", "pin a filtered group")
        window.orderOut(nil)
        try await checkMenuBar()
        try await checkWindow(useSystemGlass: false)
        if #available(macOS 26, *) { try await checkWindow(useSystemGlass: true) }
        let scale = TemperatureScale(200...450)
        Tests.check(scale?.mireds(-1) == 450 && scale?.mireds(101) == 200, "hardware temperature limits")
        Tests.check(scale?.position(5000) == 100 && TemperatureScale(200...200) == nil, "fixed temperature")
        Tests.check(TemperatureScale(153...500)?.mireds(50) == 234, "linear kelvin midpoint")
    }

    private func checkMenuBar() async throws {
        let home = SimulatedBridge()
        let fixture = Controller(simulation: home)
        await fixture.reload()
        let button = NSButton()
        var visible = false
        let menu = MenuBar(button: button, model: fixture, togglePanel: { visible.toggle() },
                           dismissPanel: { visible = false })
        func primary() {
            Tests.check(button.sendAction(button.action, to: button.target), "menu bar button dispatches its action")
        }
        primary()
        Tests.check(visible && !fixture.busy, "no shortcut opens the controls")
        fixture.pin(home.lights[0].id)
        fixture.select(home.lights[2].id)
        let on = button.image?.tiffRepresentation
        Tests.check(on != nil && button.image?.isTemplate == true && button.toolTip?.contains("On") == true,
                    "lit shortcut has a template bulb and an explicit on state")
        primary()
        try await Tests.waitUntil { !fixture.busy && !fixture.reading }
        Tests.check(!visible && !home.lights[0].on && !home.lights[2].on, "first click closes controls and switches only the pin")
        Tests.check(button.image?.tiffRepresentation != on && button.toolTip?.contains("Off") == true,
                    "off has a distinct bulb and label")
        primary()
        try await Tests.waitUntil { !fixture.busy && !fixture.reading }
        Tests.check(home.lights[0].on && home.lights[0].bri == 183, "closed panel click restores pinned light and level")
        for kind in [NSEvent.EventType.rightMouseUp, .leftMouseUp] {
            guard let event = NSEvent.mouseEvent(with: kind, location: .zero,
                modifierFlags: kind == .leftMouseUp ? [.control] : [], timestamp: 0,
                windowNumber: 0, context: nil, eventNumber: 1, clickCount: 1, pressure: 1) else { throw HueError.invalid }
            menu.activate(event: event)
            Tests.check(visible == (kind == .rightMouseUp) && !fixture.busy, "secondary clicks only toggle the panel")
        }
        home.lights[0].on = false
        await fixture.reload(shortcutOnly: true)
        Tests.check(button.toolTip?.contains("Off") == true, "external changes refresh the bulb")
        fixture.pin(home.lights[3].id)
        primary()
        try await Tests.waitUntil { !fixture.busy && !fixture.reading }
        Tests.check(home.lights.allSatisfy { !$0.on }, "group shortcut switches its members")
        fixture.page = .setup
        primary()
        Tests.check(visible && !fixture.busy, "setup click never sends a command")
    }

    // Exercise the actual menu bar window separately from the mouse event fixture.
    private func checkWindow(useSystemGlass: Bool) async throws {
        let home = SimulatedBridge()
        let fixture = Controller(simulation: home)
        let panel = LampWindow(model: fixture, useSystemGlass: useSystemGlass)
        panel.setFrameOrigin(NSPoint(x: -10000, y: -10000))
        panel.alphaValue = 0
        panel.ignoresMouseEvents = true
        panel.orderBack(nil)
        defer { panel.orderOut(nil) }
        await fixture.reload()
        try await Tests.waitUntil { panel.frame.height > 450 && panel.frame.size == panel.host.fittingSize }
        Tests.check(panel.frame.width == 360, "glass window tracks content on initial load")
        if useSystemGlass {
            Tests.check(panel.contentView.map { String(describing: type(of: $0)) } == "NSGlassEffectView",
                        "native glass surface")
        } else {
            Tests.check(panel.contentView is NSVisualEffectView, "frosted material surface")
        }
        Tests.check(panel.contentView?.layer?.cornerRadius == 32 && panel.contentView?.layer?.masksToBounds == true,
                    "the window masks its own glass corners")
        Tests.check(panel.host.layer?.cornerRadius == 32 && panel.host.layer?.masksToBounds == true,
                    "the hosting layer clips highlights at the same radius")
        @MainActor func countGlass(_ view: NSView) -> Int {
            let glass = String(describing: type(of: view)) == "NSGlassEffectView" ? 1 : 0
            if glass == 1 {
                Tests.check(view.layer?.masksToBounds == true && view.layer?.cornerRadius == view.bounds.height / 2,
                            "each native lens is clipped to half its actual height")
            }
            return glass + view.subviews.map(countGlass).reduce(0, +)
        }
        if #available(macOS 26, *), !NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency,
           !NSWorkspace.shared.accessibilityDisplayShouldIncreaseContrast {
            Tests.check(countGlass(panel.host) >= 3, "power, brightness and temperature use system glass")
        }
        let initial = panel.frame
        fixture.section = .group
        try await settle()
        Tests.check(panel.frame == initial && panel.host.fittingSize == initial.size, "stable room panel")
        home.lights.removeAll { $0.id.kind == .group }
        await fixture.reload()
        try await settle()
        Tests.check(panel.frame == initial && panel.host.fittingSize == initial.size, "stable empty tab")
        fixture.section = .light
        try await settle()
        Tests.check(panel.frame == initial, "stable return to lights")
        fixture.page = .settings
        try await Tests.waitUntil(detail: {
            "Settings window \(panel.frame.size), host \(panel.host.frame.size), ideal \(panel.host.fittingSize)"
        }) { panel.frame.height < 390 }
        Tests.check(panel.frame.size == panel.host.fittingSize, "glass window resizes to settings")
        fixture.page = .lights
        try await Tests.waitUntil { panel.frame.size == initial.size && panel.host.frame.size == initial.size }
        Tests.check(panel.host.fittingSize == initial.size, "the lights panel expands after settings")
        panel.cancelOperation(nil)
        Tests.check(!panel.isVisible, "escape dismisses the panel")
    }
}
