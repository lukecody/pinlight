import AppKit

struct Target: Hashable {
    enum Kind: String { case light, group }
    let kind: Kind
    let id: String
    var valid: Bool { !id.isEmpty && id.count <= 10 && id.utf8.allSatisfy { (48...57).contains($0) } }
    var path: String { kind == .light ? "/lights/\(id)" : "/groups/\(id)" }
    var writePath: String { path + (kind == .light ? "/state" : "/action") }
}

enum HueError: LocalizedError, Equatable {
    case unauthorized, linkButton, unreachable, invalid, rejected, noBridge, credential, missing
    var errorDescription: String? {
        switch self {
        case .unauthorized: return "Access expired. Pair with your bridge again."
        case .linkButton: return "Press the round button on the bridge, then try again."
        case .unreachable: return "Bridge offline. Check Wi-Fi and Local Network access."
        case .invalid: return "Unexpected reply from the bridge."
        case .rejected: return "The bridge couldn’t apply that change."
        case .noBridge: return "No bridge found. Check Wi-Fi and Local Network access."
        case .credential: return "Couldn’t access the login keychain."
        case .missing: return "This light is no longer on the bridge."
        }
    }
}

struct Patch: Codable, Equatable {
    var on: Bool
    var bri: Int?
    var ct: Int?
    var hue: Int?
    var sat: Int?

    static func brightness(_ percent: Int) -> Self {
        Patch(on: true, bri: Int((Double(min(100, max(1, percent))) * 2.54).rounded()))
    }

    /// Keep independent edits while coalescing a drag. White and colour modes are exclusive.
    mutating func merge(_ next: Patch) {
        on = next.on
        bri = next.bri ?? bri
        if next.ct != nil || next.hue != nil {
            ct = next.ct
            hue = next.hue
            sat = next.sat
        }
    }
}

struct Light: Identifiable {
    let id: Target
    var name: String
    var on: Bool
    var reachable = true
    var bri: Int?
    var ct: Int?
    var hue: Int?
    var sat: Int?
    var xy: [Double]?
    var mode: String?
    var ctRange = 153...500
    var percent: Int? { bri.map { max(1, Int((Double($0) / 2.54).rounded())) } }
    var status: String {
        if !reachable { return "Offline" }
        return on ? percent.map { "\($0)%" } ?? "On" : "Off"
    }
    var color: NSColor {
        if mode == "xy", let xy, xy.count == 2 { return Colour.xy2color(xy[0], xy[1]) }
        if mode != "ct", let hue, let sat {
            return NSColor(hue: CGFloat(hue) / 65535, saturation: CGFloat(sat) / 254, brightness: 1, alpha: 1)
        }
        return Colour.ct2color(ct ?? 345)
    }

    mutating func apply(_ edit: Patch) {
        on = edit.on
        if let bri = edit.bri { self.bri = bri }
        if let ct = edit.ct { self.ct = ct; mode = "ct" }
        if let hue = edit.hue { self.hue = hue; sat = edit.sat; mode = "hs" }
    }
}

enum HueJSON {
    private struct Resource: Decodable {
        struct State: Decodable {
            let on, any_on, reachable: Bool?
            let bri, ct, hue, sat: Int?
            let xy: [Double]?
            let colormode: String?
        }
        struct Capabilities: Decodable {
            struct Control: Decodable {
                struct Range: Decodable { let min, max: Int? }
                let ct: Range?
            }
            let control: Control?
        }
        let name, type: String?
        let state, action: State?
        let capabilities: Capabilities?
        let lights: [String]?
    }

    static func check(_ data: Data, status: Int, write: Bool = false) throws {
        if status == 401 || status == 403 { throw HueError.unauthorized }
        guard (200..<300).contains(status) else { throw HueError.rejected }
        guard let json = try? JSONSerialization.jsonObject(with: data) else { throw HueError.invalid }
        if let entries = json as? [[String: Any]] {
            guard !entries.isEmpty else { throw HueError.invalid }
            for entry in entries {
                if let err = entry["error"] as? [String: Any] {
                    switch err["type"] as? Int {
                    case 1: throw HueError.unauthorized
                    case 3: throw HueError.missing
                    case 101: throw HueError.linkButton
                    default: throw HueError.rejected
                    }
                }
                guard let success = entry["success"] as? [String: Any], !success.isEmpty else { throw HueError.invalid }
            }
        } else if write || !(json is [String: Any]) { throw HueError.invalid }
    }

    static func single(_ data: Data, id: Target) throws -> Light {
        guard id.kind == .light, id.valid,
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { throw HueError.invalid }
        let wrapped = try JSONSerialization.data(withJSONObject: [id.id: json])
        guard let light = try list(wrapped, kind: .light).first else { throw HueError.invalid }
        return light
    }

    static func list(_ data: Data, kind: Target.Kind, members: [Light] = []) throws -> [Light] {
        guard let resources = try? JSONDecoder().decode([String: Resource].self, from: data) else {
            throw HueError.invalid
        }
        let group = kind == .group
        let byID = Dictionary(members.map { ($0.id.id, $0) }, uniquingKeysWith: { first, _ in first })
        var result = [Light]()
        for (key, entry) in resources {
            if group && entry.type != "Room" && entry.type != "Zone" { continue }
            guard Target(kind: kind, id: key).valid,
                  let state = group ? entry.action : entry.state,
                  let on = group ? entry.state?.any_on : state.on else { throw HueError.invalid }
            let name = entry.name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            let range = entry.capabilities?.control?.ct
            let lo = max(1, range?.min ?? 153), hi = min(1000, range?.max ?? 500)
            let children = (entry.lights ?? []).compactMap { byID[$0] }
            let reachable = group && entry.lights != nil ? children.contains { $0.reachable } : state.reachable ?? true
            var light = Light(id: Target(kind: kind, id: key), name: name.isEmpty ? "\(group ? entry.type ?? "Group" : "Light") \(key)" : name,
                              on: on, reachable: reachable, bri: state.bri.map { min(254, max(1, $0)) },
                              ct: state.ct, hue: state.hue.map { min(65535, max(0, $0)) },
                              sat: state.sat.map { min(254, max(0, $0)) }, xy: state.xy, mode: state.colormode,
                              ctRange: lo <= hi ? lo...hi : 153...500)
            if !children.isEmpty {
                if children.allSatisfy({ $0.bri == nil }) { light.bri = nil }
                if children.allSatisfy({ $0.ct == nil }) { light.ct = nil }
                if children.allSatisfy({ $0.hue == nil }) { light.hue = nil }
            }
            result.append(light)
        }
        return result.sorted {
            let order = $0.name.localizedStandardCompare($1.name)
            return order == .orderedSame ? $0.id.id < $1.id.id : order == .orderedAscending
        }
    }
}

enum Colour {
    static let whites: [(String, Int)] = [   // name, mireds (1,000,000 / kelvin)
        ("Candlelight", 500), ("Warm White", 370), ("Soft White", 333),
        ("Neutral", 250), ("Cool White", 200), ("Daylight", 153),
    ]
    static let colours: [(String, Double, Double)] = [   // name, hue degrees, saturation 0–1
        ("Red", 0, 1), ("Orange", 28, 1), ("Yellow", 52, 1), ("Green", 120, 1),
        ("Teal", 175, 1), ("Blue", 230, 1), ("Purple", 275, 1), ("Pink", 320, 0.65),
    ]

    static func ct2color(_ mired: Int) -> NSColor {
        let t = 1_000_000 / Double(max(mired, 1)) / 100
        func c(_ v: Double) -> CGFloat { CGFloat(min(max(v, 0), 255) / 255) }
        let r = t <= 66 ? 255 : 329.698727446 * pow(t - 60, -0.1332047592)
        let g = t <= 66 ? 99.4708025861 * log(t) - 161.1195681661 : 288.1221695283 * pow(t - 60, -0.0755148492)
        let b = t >= 66 ? 255 : (t <= 19 ? 0 : 138.5177312231 * log(t - 10) - 305.0447927307)
        return NSColor(srgbRed: c(r), green: c(g), blue: c(b), alpha: 1)
    }

    static func xy2color(_ x: Double, _ y: Double) -> NSColor {
        guard (0...1).contains(x), (0.000001...1).contains(y) else { return .white }
        let X = x / y, Y = 1.0, Z = (1 - x - y) / y
        var rgb = [X * 1.656492 - Y * 0.354851 - Z * 0.255038,
                   -X * 0.707196 + Y * 1.655397 + Z * 0.036152,
                   X * 0.051713 - Y * 0.121364 + Z * 1.011530].map { max($0, 0) }
        let m = rgb.max() ?? 1
        rgb = rgb.map { channel -> Double in
            let value = channel / max(m, 0.0001)
            if value <= 0.0031308 { return 12.92 * value }
            return 1.055 * pow(value, 1.0 / 2.4) - 0.055
        }
        return NSColor(srgbRed: rgb[0], green: rgb[1], blue: rgb[2], alpha: 1)
    }

}

/// The case study moves linearly in kelvin. Hue accepts reciprocal megakelvin.
struct TemperatureScale {
    let range: ClosedRange<Int>
    let warm, cool: Double

    init?(_ range: ClosedRange<Int>) {
        guard range.lowerBound > 0, range.upperBound > range.lowerBound else { return nil }
        self.range = range
        warm = 1_000_000 / Double(range.upperBound)
        cool = 1_000_000 / Double(range.lowerBound)
    }

    func position(_ kelvin: Double) -> Int {
        Int((min(1, max(0, (kelvin - warm) / (cool - warm))) * 100).rounded())
    }

    func mireds(_ position: Int) -> Int {
        let kelvin = warm + (cool - warm) * Double(min(100, max(0, position))) / 100
        return min(range.upperBound, max(range.lowerBound, Int((1_000_000 / kelvin).rounded())))
    }
}
