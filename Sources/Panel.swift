import SwiftUI

struct Panel: View {
    @ObservedObject var model: Controller
    @Environment(\.colorScheme) private var scheme
    @Environment(\.accessibilityReduceTransparency) private var solid
    @Environment(\.accessibilityReduceMotion) private var still
    @Environment(\.colorSchemeContrast) private var contrast
    var interactive = true
    var dark: Bool { scheme == .dark }
    var ink: Color { dark ? .white : Color(white: 0.09) }
    var muted: Color { ink.opacity(contrast == .increased ? 0.90 : 0.72) }
    var accent: Color { dark ? Color(red: 1, green: 0.65, blue: 0.32) : Color(red: 0.70, green: 0.26, blue: 0.02) }
    var opaque: Bool { solid || contrast == .increased }
    var paper: Color { dark ? Color(red: 0.105, green: 0.10, blue: 0.115) : Color(red: 0.973, green: 0.97, blue: 0.96) }
    var tile: Color { .white.opacity(dark ? 0.085 : 0.42) }
    var shell: RoundedRectangle { RoundedRectangle(cornerRadius: 32, style: .continuous) }
    var surface: RoundedRectangle { RoundedRectangle(cornerRadius: 20, style: .continuous) }
    var glow: Color {
        guard model.page == .lights, let lamp = model.selected, lamp.on, lamp.reachable, !model.offline else { return .clear }
        return Color(nsColor: lamp.color).opacity(sqrt(Double(lamp.percent ?? 100) / 100))
    }

    var backdrop: some View {
        ZStack {
            let density = interactive ? (dark ? 0.28 : 0.30) : (dark ? 0.72 : 0.82)
            paper.opacity(opaque ? 1 : density)
            LinearGradient(colors: [.white.opacity(dark ? 0.12 : 0.42), .clear, .white.opacity(0.06)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            RadialGradient(colors: [glow.opacity(dark ? 0.52 : 0.55), .clear],
                           center: UnitPoint(x: 0.17, y: 0.17), startRadius: 5, endRadius: 230)
        }
    }

    var body: some View {
        VStack(spacing: 14) {
            HStack(spacing: 10) {
                if model.page != .lights && model.connected {
                    icon("chevron.left", "Back") { model.cancelSetup() }
                } else {
                    Image(systemName: "lamp.table").font(.system(size: 16, weight: .light)).foregroundColor(accent)
                }
                let title = model.page == .settings ? "Settings" : model.page == .lights ? model.selected?.name ?? "Office Lamp" : "Office Lamp"
                Text(title).font(.system(size: 17, weight: .semibold)).lineLimit(1).help(title)
                if model.demo && interactive { Text("Demo").foregroundStyle(muted).font(.caption) }
                Spacer()
                if model.page == .lights {
                    icon("arrow.clockwise", "Refresh lights") { model.refresh() }.disabled(model.reading || model.busy)
                    icon("gearshape", "Settings") { model.page = .settings }
                } else {
                    icon("power", "Quit Office Lamp") { NSApp.terminate(nil) }
                }
            }.frame(height: 22).padding(.horizontal, 2).zIndex(1)
            if let message = model.message {
                HStack(spacing: 10) {
                    Image(systemName: "exclamationmark.triangle.fill").foregroundColor(accent)
                    Text(message).fixedSize(horizontal: false, vertical: true)
                    Spacer(minLength: 0)
                    if model.page == .lights {
                        Button("Retry") { model.refresh() }.buttonStyle(.plain).foregroundColor(accent).disabled(model.reading || model.busy)
                    }
                }.font(.system(size: 12)).padding(12).background(accent.opacity(0.1), in: RoundedRectangle(cornerRadius: 12))
            }
            switch model.page {
            case .lights:
                if let light = model.selected {
                    controls(light).disabled(model.offline)
                    list
                } else {
                    if model.reading { ProgressView().controlSize(.small).padding(30) }
                    else if model.message == nil { Text("Add a light in the Hue app, then refresh.").padding(.vertical, 30) }
                }
            case .settings: settings
            case .setup: setup
            }
        }
        .padding(16)
        .frame(width: 360)
        .background(backdrop)
        .clipShape(shell)
        .overlay(GlassRim(shape: shell, strength: interactive && !opaque ? 0.72 : 0.96))
        .foregroundColor(ink)
        .tint(accent)
    }

    func icon(_ symbol: String, _ label: String, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 14, weight: .regular))
                .foregroundColor(ink).frame(width: 29, height: 29)
                .background(tile, in: Circle())
                .overlay(GlassRim(shape: Circle(), strength: 0.84))
                .contentShape(Circle()).padding(-3.5)
        }.buttonStyle(GlassPress()).help(label).accessibilityLabel(label)
    }

    func controls(_ light: Light) -> some View {
        let lit = light.on && light.reachable && !model.offline
        let tint = Color(nsColor: light.color)
        let intensity = lit ? Double(light.percent ?? 100) / 100 : 0
        let coloured = light.mode == "hs" || light.mode == "xy"
        let kelvin = 1_000_000 / Double(max(1, light.ct ?? 370))
        let cool = min(1, max(0, (kelvin - 2000) / 4500))
        let bulb = lit ? tint : Color(red: 1, green: 0.82, blue: 0.56)
        return VStack(spacing: 12) {
            HStack(spacing: 14) {
                Button { model.power(light) } label: {
                    Lamp(tint: tint, intensity: intensity, cool: cool, coloured: coloured)
                        .frame(width: 94, height: 138)
                        .background(RadialGradient(colors: [bulb.opacity(0.85 * intensity), .clear],
                            center: .center, startRadius: 10, endRadius: 95)
                            .frame(width: 195, height: 195).offset(y: -33).allowsHitTesting(false))
                        .contentShape(Rectangle())
                        .animation(still ? nil : .easeOut(duration: 0.34), value: lit)
                }.buttonStyle(GlassPress()).disabled(!light.reachable)
                    .accessibilityLabel("Switch " + light.name)
                    .help(lit ? "Turn off" : "Turn on")
                VStack(alignment: .leading, spacing: 7) {
                    Button { model.power(light) } label: {
                        HStack(spacing: 8) {
                            Image(systemName: "power").font(.system(size: 14, weight: .light)).frame(width: 17).foregroundColor(dark ? bulb : accent)
                                .shadow(color: bulb.opacity(0.6), radius: 4)
                            Text("Power")
                            Spacer()
                            if model.offline || !light.reachable {
                                Text("Offline").font(.callout)
                            } else {
                                Capsule().fill(lit ? (dark ? bulb : accent) : ink.opacity(0.22))
                                    .frame(width: 36, height: 22)
                                    .overlay(alignment: lit ? .trailing : .leading) {
                                        Circle().fill(.white).padding(2)
                                            .shadow(color: .black.opacity(0.28), radius: 2, y: 1)
                                    }
                                    .animation(still ? nil : .easeOut(duration: 0.16), value: lit)
                            }
                        }.font(.system(size: 13, weight: .semibold))
                            .foregroundColor(ink).padding(.horizontal, 16).frame(height: 40)
                            .background(Lens(interactive: interactive, tint: bulb))
                            .contentShape(Capsule())
                    }.buttonStyle(GlassPress()).disabled(!light.reachable)
                        .accessibilityLabel("Turn " + light.name + (lit ? " off" : " on"))
                        .accessibilityValue(lit ? "On" : "Off")
                    if !light.reachable && !model.offline {
                        Text("Check the wall switch, then refresh.").font(.callout).fixedSize(horizontal: false, vertical: true)
                    } else {
                        if let level = light.percent {
                            LensSlider(interactive: interactive, name: "Brightness", symbol: "sun.max",
                                readout: lit ? "\(level)%" : "0%", value: lit ? level : 0, tint: bulb) { next in
                                model.send(next == 0 ? Patch(on: false) : Patch.brightness(next), to: light.id)
                            }
                        }
                        if light.ct != nil, let range = TemperatureScale(light.ctRange) {
                            LensSlider(interactive: interactive, name: "Temperature", symbol: "thermometer.medium",
                                readout: coloured ? "Colour" : "\(Int((kelvin / 10).rounded()) * 10)K",
                                value: coloured ? 0 : range.position(kelvin), tint: bulb) { next in
                                model.showColours = false
                                model.send(Patch(on: true, ct: range.mireds(next)), to: light.id)
                            }
                        }
                    }
                }.frame(maxWidth: .infinity, alignment: .leading)
            }.frame(height: 138)

            if light.reachable && (light.ct != nil || light.hue != nil) { palette(light) }
        }
    }

    func palette(_ light: Light) -> some View {
        let colours = light.ct == nil || (model.showColours && light.hue != nil)
        return VStack(spacing: 10) {
            HStack {
                segments {
                    if light.ct != nil { tab("Whites", !colours) { model.showColours = false } }
                    if light.hue != nil { tab("Colours", colours) { model.showColours = true } }
                }
                Spacer()
                if colours {
                    Button { model.pickColour(light) } label: {
                        Label("Custom", systemImage: "eyedropper").font(.system(size: 12, weight: .medium))
                            .foregroundColor(accent)
                    }.buttonStyle(.plain).help("Custom colour")
                }
            }.frame(height: 22)
            HStack(spacing: 0) {
                if colours {
                    ForEach(Colour.colours.indices, id: \.self) { index in
                        let (name, deg, sat) = Colour.colours[index]
                        let value = Int(deg / 360 * 65535)
                        let saturation = Int(sat * 254)
                        swatch(name, Color(hue: deg / 360, saturation: sat * 0.72, brightness: 0.96),
                               light.mode == "hs" && light.hue == value && light.sat == saturation) {
                            model.send(Patch(on: true, hue: value, sat: saturation), to: light.id)
                        }
                    }
                } else {
                    let values = whites(for: light)
                    ForEach(values, id: \.self) { ct in
                        let name = Colour.whites.first { $0.1 == ct }?.0 ?? "\(1_000_000 / ct) K"
                        swatch(name, Color(nsColor: Colour.ct2color(ct)), light.mode == "ct" && light.ct == ct) {
                            model.send(Patch(on: true, ct: ct), to: light.id)
                        }
                    }
                }
            }
        }.padding(.horizontal, 5)
    }

    func whites(for light: Light) -> [Int] {
        let range = light.ctRange
        return Array(Set(Colour.whites.map { min(range.upperBound, max(range.lowerBound, $0.1)) })).sorted(by: >)
    }

    func segments<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        HStack(spacing: 0, content: content)
            .padding(2)
            .background(Color.black.opacity(dark ? 0.18 : 0.068), in: Capsule())
    }

    func tab(_ name: String, _ active: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(name).font(.system(size: 12, weight: .semibold))
                .foregroundColor(ink.opacity(active ? 1 : 0.75))
                .frame(height: 24).padding(.horizontal, 12)
                .background {
                    if active {
                        Capsule().fill(.white.opacity(dark ? 0.18 : 0.85))
                            .overlay(GlassRim(shape: Capsule(), strength: 0.6))
                            .shadow(color: .black.opacity(0.10), radius: 2, y: 1)
                    }
                }
                .contentShape(Capsule())
        }.buttonStyle(.plain).accessibilityAddTraits(active ? .isSelected : [])
    }

    func swatch(_ name: String, _ color: Color, _ active: Bool, _ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Circle().fill(color)
                .overlay(Circle().fill(LinearGradient(colors: [.white.opacity(0.35), .clear, .black.opacity(0.055)],
                                                      startPoint: .top, endPoint: .bottom)))
                .overlay(GlassRim(shape: Circle(), strength: 0.9))
                .shadow(color: .black.opacity(0.14), radius: 2, y: 1.5)
                .frame(width: 27, height: 27).padding(3)
                .overlay(Circle().strokeBorder(active ? ink : .clear, lineWidth: 1.5))
                .frame(maxWidth: .infinity).contentShape(Rectangle())
        }.buttonStyle(.plain).help(name).accessibilityLabel(name).accessibilityAddTraits(active ? .isSelected : [])
    }

    var list: some View {
        let visible = model.visible
        let count = model.largestSection
        return VStack(spacing: 9) {
            Divider().overlay(ink.opacity(0.1))
            HStack {
                segments {
                    tab("Lights", model.section == .light) { model.section = .light }
                    tab("Rooms & zones", model.section == .group) { model.section = .group }
                }
                Spacer()
                Text("\(visible.count)").foregroundStyle(muted).font(.callout)
            }.padding(.horizontal, 5).frame(height: 22)
            if count > 4 {
                HStack(spacing: 7) {
                    Image(systemName: "magnifyingglass").foregroundStyle(muted)
                    TextField("Search by name", text: $model.query).textFieldStyle(.plain)
                    if !model.query.isEmpty {
                        Button { model.query = "" } label: { Image(systemName: "xmark.circle.fill") }
                            .buttonStyle(.plain).foregroundStyle(muted).accessibilityLabel("Clear search")
                    }
                }.padding(.horizontal, 11).frame(height: 30).background(tile, in: Capsule())
            }
            Group {
                if visible.isEmpty {
                    Text(model.query.isEmpty ? "No \(model.section == .light ? "lights" : "rooms or zones") found." : "No matches")
                        .foregroundStyle(muted).frame(maxWidth: .infinity, minHeight: 44)
                } else if visible.count > 4 && interactive {
                    ScrollView {
                        LazyVStack(spacing: 0) { ForEach(visible) { row($0) } }
                    }.id(model.section).id(model.query)
                } else {
                    VStack(spacing: 0) { ForEach(visible.prefix(4)) { row($0) } }
                }
            }
            .clipShape(surface)
            .background(tile, in: surface)
            .overlay(GlassRim(shape: surface, strength: 0.26))
            .frame(height: CGFloat(max(1, min(4, count)) * 44), alignment: .top)
        }
    }

    func row(_ light: Light) -> some View {
        let pinned = model.shortcut == light.id
        let active = model.focus == light.id
        return HStack(spacing: 9) {
            Button { model.select(light.id) } label: {
                HStack(spacing: 10) {
                    Image(systemName: light.id.kind == .group ? "square.grid.2x2" :
                            !light.reachable ? "lightbulb.slash" : "lightbulb")
                        .font(.system(size: 14, weight: .light))
                        .foregroundColor(active ? accent : muted).frame(width: 18)
                    Text(light.name).fontWeight(active ? .semibold : .regular).lineLimit(1)
                    Spacer(minLength: 0)
                    Text(light.status).font(.system(size: 12).monospacedDigit()).foregroundStyle(muted)
                }.frame(height: 40).contentShape(Rectangle())
            }.buttonStyle(.plain).help("Adjust \(light.name)").accessibilityAddTraits(active ? .isSelected : [])
            Button { model.pin(pinned ? nil : light.id) } label: {
                Image(systemName: pinned ? "pin.fill" : "pin").font(.system(size: 14, weight: .light))
                    .rotationEffect(.degrees(42))
                    .foregroundColor(pinned ? accent : muted.opacity(opaque ? 1 : 0.8))
                    .frame(width: 28, height: 34).contentShape(Rectangle())
            }.buttonStyle(.plain).help(pinned ? "Unpin" : "Use for menu bar click")
                .accessibilityLabel("\(pinned ? "Unpin" : "Pin") \(light.name)")
            Toggle(isOn: Binding(get: { light.on }, set: { model.send(Patch(on: $0), to: light.id) })) { EmptyView() }
                .accessibilityLabel(light.name)
                .toggleStyle(LampSwitch(accent: accent)).disabled(!light.reachable || model.offline)
        }.padding(.horizontal, 10).frame(height: 36)
            .background {
                if active {
                    RoundedRectangle(cornerRadius: 17, style: .continuous)
                        .fill(.white.opacity(dark ? 0.13 : 0.68))
                        .overlay(GlassRim(shape: RoundedRectangle(cornerRadius: 17), strength: 0.19))
                        .shadow(color: .black.opacity(0.06), radius: 3, y: 1)
                }
            }
            .padding(.horizontal, 4).frame(height: 44)
    }

    var settings: some View {
        VStack(alignment: .leading, spacing: 16) {
            Toggle(isOn: Binding(get: { model.login }, set: model.changeLogin)) { Text("Launch at login").padding(.trailing, 14) }
                .toggleStyle(LampSwitch(accent: accent)).disabled(model.demo && interactive)
            Divider().overlay(ink.opacity(0.1))
            Label(model.demo && interactive ? "Simulated bridge" : "Philips Hue bridge", systemImage: "network")
            Button("Pair with a bridge…") { model.message = nil; model.page = .setup }.buttonStyle(.plain).foregroundColor(accent).disabled((model.demo && interactive) || model.busy)
            Divider().overlay(ink.opacity(0.1))
            Text("Click the menu bar lamp to toggle your pinned light. Right-click or Control-click to open this panel.")
                .foregroundStyle(muted).fixedSize(horizontal: false, vertical: true)
            Button("Quit Office Lamp") { NSApp.terminate(nil) }.buttonStyle(.plain).keyboardShortcut("q")
        }.frame(maxWidth: .infinity, alignment: .leading).padding(16).background(tile, in: surface).overlay(GlassRim(shape: surface, strength: 0.6))
    }

    var setup: some View {
        VStack(spacing: 12) {
            Lamp(tint: .orange).frame(width: 104, height: 104)
            Text(model.candidate == nil ? "Connect to Hue" : "Press the bridge button").font(.title2.bold())
            Text(model.candidate == nil
                 ? "Join the same network as your Hue bridge and allow Local Network access on this Mac."
                 : "Press the round button on your Hue bridge, then click Pair within 30 seconds.")
                .foregroundStyle(muted).multilineTextAlignment(.center).fixedSize(horizontal: false, vertical: true)
            if model.pairing {
                ProgressView().controlSize(.small)
                Button("Cancel") { model.cancelSetup() }
            } else {
                Button { model.pair() } label: {
                    Text(model.candidate == nil ? "Find bridge" : "Pair").fontWeight(.semibold)
                        .foregroundColor(dark ? .black : .white).padding(.horizontal, 20).padding(.vertical, 9)
                        .background(accent, in: Capsule())
                }.buttonStyle(.plain)
            }
        }.padding(.horizontal, 24).padding(.bottom, 20)
    }
}

private struct LensSlider: View {
    @Environment(\.colorScheme) private var scheme
    let interactive: Bool
    let name: String
    let symbol: String
    let readout: String
    let value: Int
    let tint: Color
    let set: (Int) -> Void

    var body: some View {
        let dark = scheme == .dark
        let ink = dark ? Color.white : Color(white: 0.09)
        return VStack(spacing: 6) {
            HStack(spacing: 8) {
                Image(systemName: symbol).font(.system(size: 14, weight: .light)).frame(width: 17)
                Text(name)
                Spacer(minLength: 2)
                Text(readout).monospacedDigit().fontWeight(.medium).opacity(0.92)
            }.font(.system(size: 13, weight: .semibold))
            GeometryReader { geo in
                let fraction = Double(value) / 100
                ZStack(alignment: .leading) {
                    Capsule().fill(ink.opacity(0.22)).frame(height: 3)
                    if name == "Temperature" {
                        Capsule().fill(LinearGradient(colors: [.orange, .white, Color(red: 0.39, green: 0.75, blue: 1)],
                                                       startPoint: .leading, endPoint: .trailing)).frame(height: 3)
                    } else {
                        Capsule().fill(tint).brightness(dark ? 0 : -0.28).frame(width: geo.size.width * fraction, height: 3)
                    }
                    Circle().fill(.white).frame(width: 9, height: 9)
                        .shadow(color: .black.opacity(0.45), radius: 1.5, y: 0.5)
                        .offset(x: (geo.size.width - 9) * fraction)
                }.frame(height: 3)
            }.frame(height: 3)
        }.foregroundColor(ink).padding(.horizontal, 16).padding(.bottom, 3).frame(height: 42)
            .background(Lens(interactive: interactive, tint: tint))
            .overlay {
                if interactive { DimmerInput(percent: value, set: set) }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(name)
            .accessibilityValue(readout)
            .accessibilityAdjustableAction { direction in
                set(min(100, max(0, value + (direction == .increment ? 5 : -5))))
            }
    }
}

private struct LampSwitch: ToggleStyle {
    let accent: Color
    @Environment(\.isEnabled) var enabled
    @Environment(\.accessibilityReduceMotion) var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        HStack(spacing: 0) {
            configuration.label
            Button { configuration.isOn.toggle() } label: {
                Capsule().fill((configuration.isOn ? accent : Color.secondary.opacity(0.32)).gradient)
                    .frame(width: 34, height: 21)
                    .overlay(GlassRim(shape: Capsule(), strength: 0.48))
                    .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                        Circle().fill(.white).shadow(color: .black.opacity(0.16), radius: 1, y: 1).padding(2)
                    }
                    .animation(reduceMotion ? nil : .easeOut(duration: 0.16), value: configuration.isOn)
                    .opacity(enabled ? 1 : 0.5)
                    .frame(height: 32).contentShape(Rectangle())
            }.buttonStyle(.plain)
        }.accessibilityElement(children: .combine)
            .accessibilityValue(configuration.isOn ? "On" : "Off")
    }
}

/// A real AppKit tracking surface keeps receiving drags beyond the ends of the track.
private struct DimmerInput: NSViewRepresentable {
    let percent: Int
    let set: (Int) -> Void
    @Environment(\.isEnabled) private var enabled

    func makeNSView(context: Context) -> Track { Track() }
    func updateNSView(_ view: Track, context: Context) {
        view.percent = percent
        view.change = enabled ? set : nil
    }

    final class Track: NSView {
        var percent = 1
        var change: ((Int) -> Void)?
        override func resetCursorRects() {
            if change != nil { addCursorRect(bounds, cursor: .resizeLeftRight) }
        }
        override var acceptsFirstResponder: Bool { change != nil }
        override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }
        override func mouseDown(with event: NSEvent) {
            window?.makeFirstResponder(self)
            adjust(event)
        }
        override func mouseDragged(with event: NSEvent) { adjust(event) }
        override func mouseUp(with event: NSEvent) { adjust(event) }
        private func adjust(_ event: NSEvent) {
            let x = convert(event.locationInWindow, from: nil).x
            let progress = min(1, max(0, (x - 20.5) / max(1, bounds.width - 41)))
            let next = Int((progress * 100).rounded())
            if next != percent || event.type == .leftMouseDown { change?(next); percent = next }
        }
        override func keyDown(with event: NSEvent) {
            switch event.keyCode {
            case 123, 125: change?(max(0, percent - 5))
            case 124, 126: change?(min(100, percent + 5))
            default: super.keyDown(with: event)
            }
        }
    }
}
