import SwiftUI
import Combine

struct GlassRim<S: InsettableShape>: View {
    let shape: S
    var strength = 1.0
    var body: some View {
        shape.strokeBorder(LinearGradient(stops: [
            .init(color: .white.opacity(0.82), location: 0),
            .init(color: .white.opacity(0.18), location: 0.28),
            .init(color: .white.opacity(0.05), location: 0.55),
            .init(color: .white.opacity(0.47), location: 1)
        ], startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
        .opacity(strength).allowsHitTesting(false)
    }
}

struct GlassPress: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduce
    @Environment(\.isEnabled) private var enabled
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(enabled ? (configuration.isPressed ? 0.75 : 1) : 0.46)
            .scaleEffect(configuration.isPressed && !reduce ? 0.93 : 1)
            .animation(reduce ? nil : .easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

/// Measure after SwiftUI has committed its new layout, outside the layout pass.
@MainActor final class PanelHost: NSHostingView<Panel> {
    var sizeChanged: ((CGSize) -> Void)?
    private var queued = false

    override func invalidateIntrinsicContentSize() {
        super.invalidateIntrinsicContentSize()
        requestMeasurement()
    }

    override func layout() {
        super.layout()
        requestMeasurement()
    }

    func requestMeasurement() {
        guard !queued, sizeChanged != nil else { return }
        queued = true
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.layoutSubtreeIfNeeded()
            let size = self.fittingSize
            self.queued = false
            self.sizeChanged?(size)
        }
    }
}

/// Match the compositor's clipping to the SwiftUI silhouette even during a resize.
@MainActor private func clipGlass(_ view: NSView, radius: CGFloat, continuous: Bool) {
    view.wantsLayer = true
    view.layer?.cornerCurve = continuous ? .continuous : .circular
    view.layer?.cornerRadius = radius
    view.layer?.masksToBounds = true
}

/// A clear, menu-bar-anchored window lets the system glass sample the desktop directly.
@MainActor final class LampWindow: NSPanel, NSWindowDelegate {
    private weak var anchor: NSStatusBarButton?
    let host: PanelHost
    private var pageObservation: AnyCancellable?

    override var canBecomeKey: Bool { true }

    init(model: Controller, useSystemGlass: Bool = true) {
        host = PanelHost(rootView: Panel(model: model))
        super.init(contentRect: NSRect(x: 0, y: 0, width: 360, height: 497),
                   styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        isOpaque = false
        backgroundColor = .clear
        hasShadow = true
        hidesOnDeactivate = false
        level = .popUpMenu
        isReleasedWhenClosed = false
        collectionBehavior = [.transient, .moveToActiveSpace, .fullScreenAuxiliary]
        delegate = self
        host.sizingOptions = [.intrinsicContentSize]
        host.autoresizingMask = [.width, .height]
        host.sizeChanged = { [weak self] in self?.resize($0) }
        // Older AppKit versions can skip intrinsic-size invalidation on a page
        // change. Request a fitting pass after the published value is committed.
        pageObservation = model.$page.dropFirst().sink { [weak host] _ in host?.requestMeasurement() }
        // Resolve the public macOS 26 class at runtime on Macs with an older build SDK.
        if #available(macOS 26, *), useSystemGlass,
           let type = NSClassFromString("NSGlassEffectView") as? NSView.Type {
            let glass = type.init(frame: host.frame)
            glass.setValue(32.0, forKey: "cornerRadius")
            glass.setValue(host, forKey: "contentView")
            contentView = glass
        } else {
            let material = NSVisualEffectView(frame: host.frame)
            material.material = .popover
            material.blendingMode = .behindWindow
            material.state = .active
            // Autoresizing alone can leave the window at the old height when
            // SwiftUI switches between lights and a shorter settings panel.
            host.translatesAutoresizingMaskIntoConstraints = false
            material.addSubview(host)
            NSLayoutConstraint.activate([
                host.leadingAnchor.constraint(equalTo: material.leadingAnchor),
                host.trailingAnchor.constraint(equalTo: material.trailingAnchor),
                host.topAnchor.constraint(equalTo: material.topAnchor),
                host.bottomAnchor.constraint(equalTo: material.bottomAnchor)
            ])
            contentView = material
        }
        if let contentView { clipGlass(contentView, radius: 32, continuous: true) }
        clipGlass(host, radius: 32, continuous: true)
        resize(host.fittingSize)
    }

    func show(below button: NSStatusBarButton) {
        anchor = button
        resize(host.fittingSize)
        reposition()
        makeKeyAndOrderFront(nil)
    }

    private func resize(_ size: CGSize) {
        guard size.width > 0, size.height > 0, size != frame.size else { return }
        setContentSize(size)
        reposition()
        invalidateShadow()
    }

    private func reposition() {
        guard let anchor, let bar = anchor.window, let screen = bar.screen else { return }
        let target = bar.convertToScreen(anchor.convert(anchor.bounds, to: nil))
        let safe = screen.visibleFrame.insetBy(dx: 6, dy: 6)
        let x = min(max(target.midX - frame.width / 2, safe.minX), safe.maxX - frame.width)
        setFrameTopLeftPoint(NSPoint(x: round(x), y: min(safe.maxY, target.minY - 6)))
    }

    override func cancelOperation(_ sender: Any?) { orderOut(nil) }
    func windowDidResignKey(_ notification: Notification) {
        // Let the status button finish a click that dismisses the panel. Otherwise its
        // mouse-up would see a closed panel and inadvertently toggle the lamp.
        if let anchor, let bar = anchor.window,
           bar.convertToScreen(anchor.convert(anchor.bounds, to: nil)).contains(NSEvent.mouseLocation) {
            return
        }
        orderOut(nil)
    }
    func windowDidChangeScreen(_ notification: Notification) { if isVisible { reposition() } }
}

/// Each lens has its own system material over the lamp's wash of colour.
private struct LensMaterial: NSViewRepresentable {
    let radius: CGFloat
    func makeNSView(context: Context) -> NSView {
        guard #available(macOS 26, *), let type = NSClassFromString("NSGlassEffectView") as? NSView.Type
        else { return NSView() }
        let glass = type.init(frame: .zero)
        // NSGlassEffectView.Style.clear. The dimming layer below preserves contrast in both appearances.
        glass.setValue(1, forKey: "style")
        return glass
    }
    func updateNSView(_ nsView: NSView, context: Context) {
        if #available(macOS 26, *), nsView.responds(to: NSSelectorFromString("setCornerRadius:")) {
            nsView.setValue(radius, forKey: "cornerRadius")
        }
        clipGlass(nsView, radius: radius, continuous: false)
    }
}

struct Lens: View {
    let interactive: Bool
    let tint: Color
    @Environment(\.accessibilityReduceTransparency) private var solid
    @Environment(\.colorSchemeContrast) private var contrast
    @Environment(\.accessibilityReduceMotion) private var still
    @State private var shine: CGFloat = 0.16
    @Environment(\.colorScheme) private var scheme
    private let shape = Capsule()
    private var glassOpacity: Double {
        if #available(macOS 26, *), interactive { return scheme == .dark ? 0.16 : 0.22 }
        return scheme == .dark ? 0.44 : 0.31
    }

    var body: some View {
        let opaque = solid || contrast == .increased
        GeometryReader { size in
            ZStack(alignment: .leading) {
                if interactive && !opaque {
                    LensMaterial(radius: size.size.height / 2).clipShape(shape).allowsHitTesting(false)
                }
                shape.fill(Color(white: scheme == .dark ? 0.08 : 1).opacity(opaque ? 1 : glassOpacity))
                    .shadow(color: .black.opacity(0.16), radius: 6, y: 4)
                shape.fill(LinearGradient(colors: [.white.opacity(0.24), .clear, .black.opacity(0.04), .white.opacity(0.19)],
                                          startPoint: .top, endPoint: .bottom))
                shape.fill(RadialGradient(colors: [tint.opacity(0.17), .clear],
                    center: UnitPoint(x: 0, y: 0.45), startRadius: 2, endRadius: size.size.width * 0.58))
                shape.fill(RadialGradient(colors: [.white.opacity(0.10), .clear],
                    center: UnitPoint(x: shine, y: -0.3), startRadius: 0, endRadius: 48))
                GlassRim(shape: shape, strength: 0.92)
                shape.strokeBorder(RadialGradient(colors: [.white.opacity(0.88), .clear],
                    center: UnitPoint(x: shine, y: 0), startRadius: 0, endRadius: size.size.width * 0.3), lineWidth: 1)
                shape.strokeBorder(LinearGradient(stops: [
                    .init(color: Color(red: 0.56, green: 0.74, blue: 0.98), location: 0.08),
                    .init(color: .clear, location: 0.22), .init(color: .clear, location: 0.62),
                    .init(color: tint, location: 0.82), .init(color: .clear, location: 1)
                ], startPoint: .leading, endPoint: .trailing), lineWidth: 1)
                    .mask(LinearGradient(colors: [.clear, .clear, .white], startPoint: .top, endPoint: .bottom))
            }
            .contentShape(shape)
            .onContinuousHover { phase in
                guard !still else { return }
                switch phase {
                case .active(let point): shine = min(1, max(0, point.x / max(1, size.size.width)))
                case .ended: withAnimation(.easeOut(duration: 0.28)) { shine = 0.16 }
                }
            }
        }
    }
}
