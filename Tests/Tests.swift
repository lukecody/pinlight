import SwiftUI

@MainActor final class Probe: Lighting {
    let bridge = SimulatedBridge()
    var failure: HueError?
    var fetchFailure: HueError?
    // Keep a request in flight until the test has made the competing edits.
    // A timer can expire before a busy runner has even observed the request.
    var holdRead = false
    var holdWrite = false
    var pendingRead: CheckedContinuation<Void, Never>?
    var pendingWrite: CheckedContinuation<Void, Never>?

    func finishRead() {
        holdRead = false
        pendingRead?.resume()
        pendingRead = nil
    }

    func finishWrite() {
        holdWrite = false
        pendingWrite?.resume()
        pendingWrite = nil
    }

    var writes: [(Target, Patch)] = []
    var outstanding = 0
    var peak = 0

    func fetch() async throws -> [Light] {
        if let fetchFailure { throw fetchFailure }
        let snapshot = bridge.lights
        if holdRead { await withCheckedContinuation { pendingRead = $0 } }
        return snapshot
    }

    func set(_ edit: Patch, for target: Target) async throws {
        writes.append((target, edit))
        outstanding += 1
        peak = max(peak, outstanding)
        defer { outstanding -= 1 }
        if holdWrite { await withCheckedContinuation { pendingWrite = $0 } }
        if let failure { throw failure }
        try await bridge.set(edit, for: target)
    }
}

@main @MainActor struct Tests {
    static var count = 0
    static func check(_ condition: Bool, _ label: String, line: Int = #line) {
        guard condition else { print("FAILED at line \(line): \(label)"); exit(1) }
        count += 1
    }

    static func expect(_ issue: HueError, _ operation: () throws -> Void, line: Int = #line) {
        do { try operation(); fatalError("Line \(line): expected \(issue)") }
        catch { check(error as? HueError == issue, "wrong bridge error", line: line) }
    }

    static func waitUntil(file: StaticString = #fileID, line: UInt = #line, detail: () -> String = { "" }, _ condition: () -> Bool) async throws {
        for _ in 0..<350 {
            if condition() { return }
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        fatalError("Timed out after \(count) checks. \(detail())", file: file, line: line)
    }

    static func main() {
        let app = NSApplication.shared
        app.setActivationPolicy(.prohibited)
        Task {
            do {
                if CommandLine.arguments.contains("--film") { try await Walkthrough().run(); exit(0) }
                try await run()
                try await protocolChecks()
                if !CommandLine.arguments.contains("--logic-only") {
                    try await PanelTests().run()
                }
                print("Passed \(count) checks")
                exit(0)
            } catch {
                print("Test failed", error)
                exit(1)
            }
        }
        app.run()
    }

    static func run() async throws {
        let one = Target(kind: .light, id: "1")
        let group = Target(kind: .group, id: "1")
        check(one != group, "resource kind matters")
        check(one.writePath == "/lights/1/state", "single path")
        check(group.writePath == "/groups/1/action", "room path")
        let body = try JSONEncoder().encode(Patch(on: true))
        check(String(decoding: body, as: UTF8.self) == #"{"on":true}"#, "power must preserve colour and brightness")
        for percent in 1...100 {
            let edit = Patch.brightness(percent)
            check(Light(id: one, name: "", on: true, bri: edit.bri).percent == percent, "brightness round trip")
        }
        check(Patch.brightness(-50) == .brightness(1) && Patch.brightness(120).bri == 254, "clamp")
        var change = Patch(on: true, ct: 333)
        change.merge(.brightness(81))
        change.merge(Patch(on: true, hue: 20, sat: 42))
        check(change.ct == nil && change.hue == 20 && change.bri == Patch.brightness(81).bri, "merge colour")
        change.merge(Patch(on: true, ct: 153))
        check(change.hue == nil && change.sat == nil && change.ct == 153, "merge white")
        let replies: [(String, Int, HueError)] = [
            ("[]", 200, .invalid), ("[{}]", 200, .invalid), ("{}", 200, .invalid),
            ("bad", 200, .invalid), ("", 401, .unauthorized), ("", 502, .rejected),
            (#"[{"error":{"type":101}}]"#, 200, .linkButton),
            (#"[{"error":{"type":1}}]"#, 200, .unauthorized),
            (#"[{"error":{"type":3}}]"#, 200, .missing),
            (#"[{"success":{"/on":true}},{"error":{"type":7}}]"#, 200, .rejected)
        ]
        for (raw, code, issue) in replies {
            expect(issue) { try HueJSON.check(Data(raw.utf8), status: code, write: true) }
        }
        try HueJSON.check(Data(#"[{"success":{"/on":true}}]"#.utf8), status: 200, write: true)
        let lights = try HueJSON.list(Data(#"{"1":{"name":"Lamp 10","state":{"on":true,"reachable":false}},"2":{"name":"Lamp 2","state":{"on":false,"bri":255,"ct":333},"capabilities":{"control":{"ct":{"min":190,"max":400}}}}}"#.utf8), kind: .light)
        check(lights.map(\.name) == ["Lamp 2", "Lamp 10"], "natural sort")
        check(lights.first?.ctRange == 190...400 && lights.first?.percent == 100, "limits")
        check(lights.last?.bri == nil && lights.last?.reachable == false, "unreachable plug")
        let groups = try HueJSON.list(Data(#"{"1":{"type":"Room","lights":["1","2"],"action":{"bri":120,"hue":0},"state":{"any_on":true}},"4":{"type":"Zone","lights":["1"],"action":{},"state":{"any_on":false}},"3":{"type":"Entertainment"}}"#.utf8), kind: .group, members: lights)
        check(groups.count == 2 && groups[0].on && groups[0].reachable && groups[0].hue == nil, "mixed room")
        check(groups.map(\.name) == ["Room 1", "Zone 4"], "unnamed group fallbacks")
        check(!groups[1].reachable, "all members offline")
        for bad in [#"{"1":{"state":{}}}"#, #"{"1":{"state":{"on":2}}}"#, #"{"../":{"state":{"on":true}}}"#] {
            expect(.invalid) { _ = try HueJSON.list(Data(bad.utf8), kind: .light) }
        }
        check(!Bridge.validKey("../key") && !Bridge.validKey("") && Bridge.validKey("abc-123_X"), "key validation")
        check(Address.validID("0123456789ABCDEF") && !Address.validID("oops"), "bridge identity")
        check(Address(host: "bad/host.local", ip: "127.0.0.1:80", id: "").endpoints.isEmpty, "route validation")
        check(Discovery.ipv4([Data(), Data([1])]) == nil, "short address")
        let probe = Probe()
        let controller = Controller(simulation: probe)
        controller.pin(one)
        await controller.reload()
        check(controller.selected?.id == one, "pin on open")
        controller.select(group)
        check(controller.shortcut == one && controller.section == .group, "independent focus")
        probe.bridge.lights[0].name = "Renamed"
        await controller.reload()
        check(controller.pinned?.name == "Renamed", "rename")
        probe.bridge.lights[0].on = false
        controller.leftClick()
        try await waitUntil { !controller.busy && !controller.reading }
        check(probe.writes.last?.1 == Patch(on: true), "read before toggle")
        controller.leftClick()
        controller.leftClick()
        try await waitUntil { !controller.busy }
        check(probe.writes.count == 1, "even click parity")
        probe.holdRead = true
        probe.holdWrite = true
        let stale = Task { await controller.reload() }
        try await waitUntil { probe.pendingRead != nil }
        controller.send(.brightness(25), to: one)
        try await waitUntil { probe.pendingWrite != nil }
        for value in 1...100 { controller.send(.brightness(value), to: one) }
        controller.send(Patch(on: true, ct: 333), to: one)
        probe.finishRead()
        await stale.value
        check(controller.pinned?.percent == 100, "ignore stale poll")
        probe.finishWrite()
        try await waitUntil { !controller.busy && !controller.reading }
        check(probe.writes.count == 3 && probe.writes.last?.1.ct == 333 && probe.writes.last?.1.bri == 254, "coalesce drag")
        check(probe.peak == 1, "no overlapping writes")
        probe.failure = .rejected
        controller.send(Patch(on: false), to: one)
        try await waitUntil { !controller.busy && !controller.reading }
        check(controller.pinned?.on == true && controller.message != nil, "rollback with error")
        probe.failure = nil
        probe.fetchFailure = .unreachable
        await controller.reload()
        check(controller.offline && controller.pinned != nil, "keep cached values")
        controller.send(.brightness(30), to: one)
        check(!controller.writing, "block stale control")
        probe.fetchFailure = nil
        await controller.reload()
        check(!controller.offline && controller.message == nil, "recover")
        // Flood a single run-loop turn and preserve the order of the following room edit.
        probe.writes = []
        for i in 1...10000 { controller.send(.brightness(i % 100 + 1), to: one) }
        controller.send(Patch(on: false), to: group)
        controller.send(Patch(on: true, ct: 250), to: one)
        try await waitUntil { !controller.busy && !controller.reading }
        check(probe.writes.map(\.0) == [one, group, one], "ordered across group edits")
        check(probe.writes.first?.1 == .brightness(1), "last of 10,000 values wins")
        check(probe.bridge.lights[0].on && !probe.bridge.lights[1].on, "room followed by member")
        probe.holdRead = true
        let prior = probe.writes.count
        controller.leftClick()
        try await waitUntil { probe.pendingRead != nil }
        controller.pin(group)
        probe.finishRead()
        try await waitUntil { !controller.busy }
        check(probe.writes.count == prior, "pin changed during toggle")
        controller.pin(one)
        probe.bridge.lights[0].reachable = false
        var offeredPanel = false
        controller.showPanel = { offeredPanel = true }
        controller.leftClick()
        try await waitUntil { !controller.busy }
        check(probe.writes.count == prior && offeredPanel, "no write to unplugged lamp")
        probe.bridge.lights.removeFirst()
        await controller.reload()
        check(controller.shortcut == nil, "deleted target")
        probe.fetchFailure = .unauthorized
        await controller.reload()
        check(controller.page == .setup, "revoked access")
    }
}
