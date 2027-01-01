import AppKit

/// The status button follows the shortcut, independently of the panel's selection.
@MainActor final class MenuBar: NSObject {
    private let button: NSButton
    private let model: Controller
    private let togglePanel: () -> Void
    private let dismissPanel: () -> Void

    init(button: NSButton, model: Controller, togglePanel: @escaping () -> Void,
         dismissPanel: @escaping () -> Void) {
        self.button = button
        self.model = model
        self.togglePanel = togglePanel
        self.dismissPanel = dismissPanel
        super.init()
        button.target = self
        button.action = #selector(click)
        button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        model.iconChanged = { [weak self] in self?.updateIcon() }
        updateIcon()
    }

    @objc private func click() {
        activate(event: NSApp.currentEvent)
    }

    func activate(event: NSEvent?) {
        let secondary = event?.type == .rightMouseUp || event?.modifierFlags.contains(.control) == true
        guard !secondary, model.shortcut != nil, model.page != .setup else {
            togglePanel()
            return
        }
        // A primary click must reach the shortcut even when it also closes the panel.
        dismissPanel()
        model.leftClick()
    }

    private func updateIcon() {
        let light = model.pinned
        let unavailable = model.offline || light?.reachable == false || !model.connected
        let lit = !unavailable && light?.on == true
        let symbol = unavailable ? "lightbulb.slash" : lit ? "lightbulb.max.fill" : "lightbulb"
        let description: String
        if unavailable {
            description = model.message ?? (light.map { "\($0.name) · Offline" } ?? "Office Lamp · Click to set up")
        } else if let light {
            let level = light.on ? light.percent.map { " · \($0)%" } ?? "" : ""
            description = "\(light.name) · \(lit ? "On" : "Off")\(level)"
        } else {
            description = model.shortcut == nil ? "Office Lamp · Open controls" : "Office Lamp · Checking light"
        }
        let tip = (model.demo ? "Demo · " : "") + description
        let image = NSImage(systemSymbolName: symbol, accessibilityDescription: tip)
            ?? NSImage(systemSymbolName: lit ? "lightbulb.fill" : "lightbulb", accessibilityDescription: tip)
        let configured = image?.withSymbolConfiguration(.init(pointSize: lit ? 13 : 14, weight: .regular)) ?? image
        configured?.isTemplate = true
        button.image = configured
        button.toolTip = tip
        button.setAccessibilityLabel(tip)
    }
}
