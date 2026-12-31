import SwiftUI
import ServiceManagement

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    lazy var panel = LampWindow(model: model)
    let model: Controller
    var timer: Timer?

    init(demo: Bool) {
        model = Controller(simulation: demo ? SimulatedBridge() : nil)
        super.init()
        if demo { model.pin(Target(kind: .light, id: "1")) }
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        guard let button = item.button else { return }
        button.target = self
        button.action = #selector(click)
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        model.iconChanged = { [weak self] in self?.updateIcon() }
        model.showPanel = { [weak self] in self?.openPanel() }
        updateIcon()
        NSWorkspace.shared.notificationCenter.addObserver(self, selector: #selector(wake),
            name: NSWorkspace.didWakeNotification, object: nil)
        timer = Timer.scheduledTimer(withTimeInterval: 10, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self, self.model.page != .setup else { return }
                let closed = !self.panel.isVisible
                if closed && self.model.shortcut == nil { return }
                self.model.refresh(clear: false, shortcutOnly: closed)
            }
        }
        timer?.tolerance = 1
        if model.demo || !model.connected || model.shortcut == nil || CommandLine.arguments.contains("--show-panel") { openPanel() }
        else { model.refresh() }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        openPanel()
        return true
    }

    @objc func wake() {
        DispatchQueue.main.asyncAfter(deadline: .now() + 3) { [weak self] in self?.model.refresh() }
    }

    @objc func click() {
        if panel.isVisible { panel.orderOut(nil); return }
        let event = NSApp.currentEvent
        if event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true || model.page == .setup {
            openPanel()
        } else { model.leftClick() }
    }

    func openPanel() {
        guard !panel.isVisible, let button = item.button else { return }
        if model.page != .setup {
            model.page = .lights
            model.query = ""
            if let id = model.pinned?.id { model.select(id) }
            model.refresh(clear: false)
        }
        panel.show(below: button)
    }

    func updateIcon() {
        let light = model.pinned
        let problem = model.offline || light?.reachable == false || !model.connected
        let symbol = problem ? "lightbulb.slash" : light?.on == true ? "lightbulb.fill" : "lightbulb"
        let tip = (model.demo ? "Demo · " : "") + (model.message ?? light.map { "\($0.name) · \($0.status)" }
                                                  ?? (model.connected ? "Office Lamp · Open controls" : "Office Lamp · Click to set up"))
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: tip)
        image?.isTemplate = true
        item.button?.image = image
        item.button?.toolTip = tip
        item.button?.setAccessibilityLabel(tip)
    }
}

@main
struct OfficeLamp {
    @MainActor static func main() {
        let args = Array(CommandLine.arguments.dropFirst())
        if args.first == "--login-item" {
            guard args.count == 2, ["on", "off"].contains(args[1]) else { exit(64) }
            do {
                if args[1] == "on" { try SMAppService.mainApp.register() }
                else { try SMAppService.mainApp.unregister() }
                print(SMAppService.mainApp.status == .enabled ? "Enabled" : "Disabled or awaiting approval")
                return
            } catch { print("Couldn’t change Launch at Login."); exit(1) }
        }
        let app = NSApplication.shared
        app.setActivationPolicy(.accessory)
        if args.first == "--capture" || args.first == "--capture-live" || args.first == "--dump-menu" {
            Task { await Capture.run(args) }
            app.run()
            return
        }
        let delegate = AppDelegate(demo: args.contains("--demo"))
        app.delegate = delegate
        withExtendedLifetime(delegate) { app.run() }
    }
}
