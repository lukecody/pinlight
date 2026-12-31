import SwiftUI
import ServiceManagement

@MainActor
final class SimulatedBridge: Lighting {
    var lights = [
        Light(id: Target(kind: .light, id: "1"), name: "Desk lamp", on: true, bri: 183,
              ct: 370, hue: 0, sat: 0, mode: "ct"),
        Light(id: Target(kind: .light, id: "2"), name: "Bookshelf", on: true, bri: 89,
              ct: 333, hue: 32950, sat: 181, mode: "hs"),
        Light(id: Target(kind: .light, id: "3"), name: "Ceiling", on: false, bri: 160, ct: 270, mode: "ct"),
        Light(id: Target(kind: .group, id: "1"), name: "Studio", on: true, bri: 183,
              ct: 370, hue: 0, sat: 0, mode: "ct")
    ]

    func fetch() async throws -> [Light] { lights }
    func set(_ edit: Patch, for target: Target) async throws {
        for index in lights.indices where lights[index].id == target || target.kind == .group {
            lights[index].apply(edit)
        }
        let anyOn = lights.contains { $0.id.kind == .light && $0.on }
        if let group = lights.firstIndex(where: { $0.id.kind == .group }) { lights[group].on = anyOn }
    }
}

@MainActor
final class Controller: NSObject, ObservableObject {
    enum Page { case lights, settings, setup }
    @Published var page = Page.lights
    @Published var lights: [Light] = []
    @Published var focus: Target?
    @Published var shortcut: Target?
    @Published var section = Target.Kind.light {
        didSet { if oldValue != section { query = "" } }
    }
    @Published var query = ""

    // Measure both tabs before filtering so searches and tab changes never resize the window.
    var largestSection: Int {
        let bulbs = lights.lazy.filter { $0.id.kind == .light }.count
        return max(bulbs, lights.count - bulbs)
    }
    var visible: [Light] {
        let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
        return lights.filter { $0.id.kind == section && (term.isEmpty || $0.name.localizedStandardContains(term)) }
    }
    @Published var message: String?
    @Published var offline = false
    @Published var reading = false
    @Published var pairing = false
    @Published var candidate: Address?
    @Published var showColours = false
    @Published var login = false
    @Published private(set) var writing = false

    let demo: Bool
    private var client: Lighting?
    private var colourTarget: Target?
    private var pairTask: Task<Void, Never>?
    private var revision = 0
    private var pending: [(Target, Patch)] = []
    private var confirmed: [Light] = []
    private var togglePending = false
    private var toggling = false
    var iconChanged: () -> Void = {}
    var showPanel: () -> Void = {}

    var selected: Light? { lights.first { $0.id == focus } }
    var pinned: Light? { lights.first { $0.id == shortcut } }
    var connected: Bool { client != nil }
    var busy: Bool { writing || toggling || pairing }

    init(simulation: Lighting? = nil) {
        demo = simulation != nil
        super.init()
        if let simulation {
            client = simulation
            return
        }
        login = SMAppService.mainApp.status == .enabled
        do {
            if let address = Settings.address, let key = try Credentials.load(address.id, migrate: true) {
                client = Bridge(address: address, key: key, persist: true)
                shortcut = Settings.shortcut
            }
        } catch { report(error) }
        if client == nil { page = .setup }
    }

    func report(_ error: Error) {
        let issue = error as? HueError ?? .unreachable
        message = issue.localizedDescription
        if [.unauthorized, .invalid, .unreachable].contains(issue) { offline = true }
        if issue == .unauthorized { page = .setup }
        iconChanged()
    }

    func select(_ id: Target) {
        focus = id
        section = id.kind
        showColours = selected?.mode == "hs" || selected?.mode == "xy"
    }

    func pin(_ id: Target?) {
        shortcut = id
        if !demo { Settings.shortcut = id }
        iconChanged()
    }

    private func accept(_ result: [Light]) {
        confirmed = result
        lights = result
        if largestSection <= 4 { query = "" }
        offline = false
        if pinned == nil, shortcut != nil {
            message = "Shortcut removed. Pin another light for one-click control."
            pin(nil)
        }
        if selected == nil, let id = pinned?.id ?? result.first?.id { select(id) }
        if result.isEmpty { focus = nil }
        iconChanged()
    }

    // A closed menu needs only the pinned lamp. Groups depend on member reachability.
    private func snapshot(_ service: Lighting, only id: Target?) async throws -> [Light] {
        guard let id, id.kind == .light, let index = lights.firstIndex(where: { $0.id == id }) else {
            return try await service.fetch()
        }
        var copy = lights
        do { copy[index] = try await service.light(id) }
        catch HueError.missing { return try await service.fetch() }
        return copy
    }

    func refresh(clear: Bool = true, shortcutOnly: Bool = false) {
        Task { await reload(clear: clear, shortcutOnly: shortcutOnly) }
    }

    private var needsFullRead = false
    func reload(clear: Bool = true, shortcutOnly: Bool = false) async {
        guard let client, !busy else { return }
        if reading {
            if !shortcutOnly { needsFullRead = true }
            return
        }
        let ticket = revision
        reading = true
        defer {
            reading = false
            if needsFullRead {
                needsFullRead = false
                refresh(clear: false)
            }
        }
        do {
            let result = try await snapshot(client, only: shortcutOnly ? shortcut : nil)
            guard revision == ticket else { return }
            if clear || offline { message = nil }
            accept(result)
        } catch {
            if revision == ticket {
                offline = true
                report(error)
            }
        }
    }

    // Read before toggling so a wall switch or a second Hue app can change the light.
    func leftClick() {
        guard let id = shortcut, let client, !pairing else { showPanel(); return }
        if writing {
            if let pinned, pinned.reachable { power(pinned) } else { showPanel() }
            return
        }
        togglePending.toggle()
        guard !toggling else { return }
        toggling = true
        revision += 1
        let ticket = revision
        Task {
            defer { toggling = false; togglePending = false }
            do {
                let result = try await snapshot(client, only: id)
                guard revision == ticket, shortcut == id else { return }
                message = nil
                accept(result)
                guard let pinned, pinned.reachable else { showPanel(); return }
                if togglePending { power(pinned) }
            } catch {
                guard revision == ticket, shortcut == id else { return }
                report(error)
                showPanel()
            }
        }
    }

    func power(_ light: Light) { send(Patch(on: !light.on), to: light.id) }

    /// Serialize writes across groups and their members. Merge only adjacent edits to one device.
    func send(_ edit: Patch, to id: Target) {
        guard let client, !offline, !pairing,
              let index = lights.firstIndex(where: { $0.id == id && $0.reachable }) else { return }
        revision += 1
        message = nil
        lights[index].apply(edit)
        iconChanged()
        if pending.last?.0 == id {
            let last = pending.count - 1
            pending[last].1.merge(edit)
        } else { pending.append((id, edit)) }
        guard !writing else { return }
        writing = true
        Task {
            while !pending.isEmpty {
                let (target, patch) = pending.removeFirst()
                do {
                    try await client.set(patch, for: target)
                    if let i = confirmed.firstIndex(where: { $0.id == target }) { confirmed[i].apply(patch) }
                } catch {
                    pending.removeAll()
                    let wasHiddenToggle = shortcut == target && patch.bri == nil && patch.ct == nil && patch.hue == nil
                    lights = confirmed
                    report(error)
                    if wasHiddenToggle { showPanel() }
                    break
                }
                try? await Task.sleep(nanoseconds: 110_000_000)
            }
            writing = false
            if !offline {
                // Allow a physical Hue transition to settle before reading the final value.
                let ticket = revision
                if !demo { try? await Task.sleep(nanoseconds: 400_000_000) }
                if revision == ticket { await reload(clear: false) }
            }
        }
    }

    func changeLogin(_ enabled: Bool) {
        guard !demo else { return }
        do {
            if enabled { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            login = SMAppService.mainApp.status == .enabled
            if SMAppService.mainApp.status == .requiresApproval {
                message = "Allow Office Lamp in System Settings → Login Items."
            }
        } catch { message = "Couldn’t update Login Items. Check System Settings." }
    }

    func cancelSetup() {
        pairTask?.cancel()
        pairing = false
        candidate = nil
        message = nil
        page = connected ? .lights : .setup
        if connected { refresh() }
    }

    func pair() {
        guard !demo, !busy else { return }
        pairing = true
        revision += 1
        message = nil
        pairTask = Task {
            defer { if !Task.isCancelled { pairing = false } }
            guard let address = candidate else {
                let found = await Discovery.find(timeout: 6)
                guard !Task.isCancelled else { return }
                candidate = found
                if found == nil { report(HueError.noBridge) }
                return
            }
            colourTarget = nil
            let bridge = Bridge(address: address, persist: true)
            let deadline = ContinuousClock.now.advanced(by: .seconds(30))
            do {
                while !Task.isCancelled && ContinuousClock.now < deadline {
                    do {
                        let key = try await bridge.register()
                        try Task.checkCancellation()
                        try Credentials.save(key, id: address.id)
                        if Settings.address?.id != address.id { pin(nil) }
                        Settings.save(bridge.address)
                        client = bridge
                        confirmed = []
                        lights = []
                        focus = nil
                        candidate = nil
                        offline = false
                        pairing = false
                        page = .lights
                        await reload()
                        return
                    } catch HueError.linkButton { try await Task.sleep(nanoseconds: 1_000_000_000) }
                }
                throw HueError.linkButton
            } catch {
                guard !Task.isCancelled else { return }
                if error as? HueError == .unreachable { candidate = nil }
                report(error)
            }
        }
    }
}

extension Controller {
    func pickColour(_ light: Light) {
        let panel = NSColorPanel.shared
        panel.setTarget(nil)
        panel.setAction(nil)
        panel.showsAlpha = false
        panel.color = light.color
        panel.title = "Colour · \(light.name)"
        panel.isContinuous = true
        colourTarget = light.id
        panel.setTarget(self)
        panel.setAction(#selector(colourChanged(_:)))
        panel.orderFrontRegardless()
    }

    @objc func colourChanged(_ panel: NSColorPanel) {
        guard let target = colourTarget, let c = panel.color.usingColorSpace(.sRGB) else { return }
        send(Patch(on: true, hue: Int(c.hueComponent * 65535),
                   sat: Int(c.saturationComponent * 254)), to: target)
    }
}
