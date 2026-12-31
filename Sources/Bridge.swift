import Foundation
import Security

struct Address: Equatable {
    let host: String?
    let ip: String?
    let id: String

    static func validID(_ value: String) -> Bool {
        value.count == 16 && value.allSatisfy { $0.isHexDigit && $0.isASCII }
    }

    var endpoints: [String] {
        var result: [String] = []
        var addr = in_addr()
        if let ip, inet_pton(AF_INET, ip, &addr) == 1 { result.append(ip) }
        if let host, host.lowercased().hasSuffix(".local"), host.utf8.count <= 253,
           host.utf8.allSatisfy({ (45...46).contains($0) || (48...57).contains($0)
               || (65...90).contains($0) || (97...122).contains($0) }) {
            result.append(host)
        }
        return result
    }
}

enum Settings {
    static let store = UserDefaults.standard
    static var address: Address? {
        guard let id = store.string(forKey: "bridgeID"), Address.validID(id) else { return nil }
        return Address(host: store.string(forKey: "bridgeHost"), ip: store.string(forKey: "bridgeIP"), id: id.lowercased())
    }
    static func save(_ address: Address) {
        store.set(address.host, forKey: "bridgeHost")
        store.set(address.ip, forKey: "bridgeIP")
        store.set(address.id, forKey: "bridgeID")
    }
    static var shortcut: Target? {
        get {
            guard let id = store.string(forKey: "targetID"),
                  let kind = Target.Kind(rawValue: store.string(forKey: "targetKind") ?? "") else { return nil }
            let target = Target(kind: kind, id: id)
            return target.valid ? target : nil
        }
        set {
            store.set(newValue?.kind.rawValue, forKey: "targetKind")
            store.set(newValue?.id, forKey: "targetID")
            store.removeObject(forKey: "targetName")
        }
    }
}

enum Credentials {
    private static func query(_ id: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: "local.officelamp.hue",
         kSecAttrAccount as String: id]
    }

    static func save(_ key: String, id: String) throws {
        let base = query(id)
        let data = [kSecValueData as String: Data(key.utf8)]
        var status = SecItemUpdate(base as CFDictionary, data as CFDictionary)
        if status == errSecItemNotFound {
            status = SecItemAdd(base.merging(data) { _, value in value } as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw HueError.credential }
        Settings.store.removeObject(forKey: "appKey")
    }

    static func load(_ id: String, migrate: Bool) throws -> String? {
        if let legacy = Settings.store.string(forKey: "appKey") {
            if migrate { try save(legacy, id: id) }
            return legacy
        }
        var search = query(id)
        search[kSecReturnData as String] = true
        var result: CFTypeRef?
        let status = SecItemCopyMatching(search as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = result as? Data else { throw HueError.credential }
        return String(data: data, encoding: .utf8)
    }
}

/// Bonjour and DHCP supply routing hints only. Authenticate the certificate chain and bridge ID.
final class BridgeTrust: NSObject, URLSessionTaskDelegate {
    let id: String
    init(id: String) { self.id = id }

    static let roots: [SecCertificate] = {
        guard let url = Bundle.main.url(forResource: "hue", withExtension: "pem"),
              let pem = try? String(contentsOf: url, encoding: .utf8) else { return [] }
        return pem.components(separatedBy: "-----END CERTIFICATE-----").compactMap {
            guard let b64 = $0.components(separatedBy: "-----BEGIN CERTIFICATE-----").last,
                  let bytes = Data(base64Encoded: b64, options: .ignoreUnknownCharacters) else { return nil }
            return SecCertificateCreateWithData(nil, bytes as CFData)
        }
    }()

    func matches(_ trust: SecTrust) -> Bool {
        guard Address.validID(id), !Self.roots.isEmpty,
              SecTrustSetPolicies(trust, SecPolicyCreateBasicX509()) == errSecSuccess,
              SecTrustSetAnchorCertificates(trust, Self.roots as CFArray) == errSecSuccess,
              SecTrustSetAnchorCertificatesOnly(trust, true) == errSecSuccess,
              SecTrustSetNetworkFetchAllowed(trust, false) == errSecSuccess,
              SecTrustEvaluateWithError(trust, nil),
              let chain = SecTrustCopyCertificateChain(trust) as? [SecCertificate],
              chain.count > 1, let leaf = chain.first else { return false }
        var name: CFString?
        return SecCertificateCopyCommonName(leaf, &name) == errSecSuccess
            && (name as String?)?.lowercased() == id.lowercased()
    }

    func urlSession(_ session: URLSession, didReceive challenge: URLAuthenticationChallenge,
                    completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void) {
        guard challenge.protectionSpace.authenticationMethod == NSURLAuthenticationMethodServerTrust,
              let trust = challenge.protectionSpace.serverTrust, matches(trust) else {
            completionHandler(.cancelAuthenticationChallenge, nil)
            return
        }
        completionHandler(.useCredential, URLCredential(trust: trust))
    }

    func urlSession(_ session: URLSession, task: URLSessionTask, willPerformHTTPRedirection response: HTTPURLResponse,
                    newRequest request: URLRequest, completionHandler: @escaping (URLRequest?) -> Void) {
        completionHandler(nil)
    }
}

@MainActor
protocol Lighting {
    func fetch() async throws -> [Light]
    func light(_ id: Target) async throws -> Light
    func set(_ edit: Patch, for target: Target) async throws
}

extension Lighting {
    func light(_ id: Target) async throws -> Light {
        guard let match = try await fetch().first(where: { $0.id == id }) else { throw HueError.missing }
        return match
    }
}

@MainActor
final class Bridge: Lighting {
    private(set) var address: Address
    private var key: String?
    private let session: URLSession
    private let persist: Bool

    init(address: Address, key: String? = nil, persist: Bool = false,
         configuration config: URLSessionConfiguration = .ephemeral) {
        self.address = address
        self.key = key
        self.persist = persist
        config.timeoutIntervalForRequest = 2
        config.timeoutIntervalForResource = 4
        config.urlCache = nil
        config.urlCredentialStorage = nil
        config.httpShouldSetCookies = false
        session = URLSession(configuration: config, delegate: BridgeTrust(id: address.id), delegateQueue: nil)
    }

    deinit { session.invalidateAndCancel() }

    private func call(_ path: String, method: String = "GET", body: Data? = nil) async throws -> Data {
        var route = address
        for pass in 0...1 {
            for endpoint in route.endpoints {
                try Task.checkCancellation()
                guard let url = URL(string: "https://\(endpoint)\(path)") else { continue }
                var request = URLRequest(url: url)
                request.httpMethod = method
                request.httpBody = body
                request.setValue("application/json", forHTTPHeaderField: "Content-Type")
                do {
                    let (data, response) = try await session.data(for: request)
                    guard let http = response as? HTTPURLResponse else { throw HueError.invalid }
                    try HueJSON.check(data, status: http.statusCode, write: method != "GET")
                    // A working Bonjour route supersedes a stale DHCP address. Avoid paying
                    // the same timeout on every future click.
                    if endpoint == route.host, route.ip != nil {
                        route = Address(host: endpoint, ip: nil, id: route.id)
                    }
                    if address != route {
                        address = route
                        if persist && Settings.address?.id == route.id { Settings.save(route) }
                    }
                    return data
                } catch is URLError {
                    try Task.checkCancellation()
                    // An ambiguous POST may already have registered a new user.
                    if method == "POST" { throw HueError.unreachable }
                }
            }
            guard pass == 0, let fresh = await Discovery.find(id: address.id), fresh != route else { break }
            route = fresh
        }
        throw HueError.unreachable
    }

    func register() async throws -> String {
        let body = try JSONEncoder().encode(["devicetype": "office_lamp#mac"])
        let data = try await call("/api", method: "POST", body: body)
        guard let items = try JSONSerialization.jsonObject(with: data) as? [[String: [String: String]]],
              let user = items.first?["success"]?["username"], Self.validKey(user) else { throw HueError.invalid }
        key = user
        return user
    }

    static func validKey(_ value: String) -> Bool {
        !value.isEmpty && value.count <= 128 && value.allSatisfy {
            $0.isASCII && ($0.isLetter || $0.isNumber || $0 == "-" || $0 == "_")
        }
    }

    private func api(_ path: String, edit: Patch? = nil) async throws -> Data {
        guard let key, Self.validKey(key) else { throw HueError.unauthorized }
        return try await call("/api/\(key)\(path)", method: edit == nil ? "GET" : "PUT",
                              body: try edit.map { try JSONEncoder().encode($0) })
    }

    func fetch() async throws -> [Light] {
        let lights = try HueJSON.list(await api("/lights"), kind: .light)
        let rooms = try HueJSON.list(await api("/groups"), kind: .group, members: lights)
        return lights + rooms
    }

    func light(_ id: Target) async throws -> Light {
        guard id.kind == .light, id.valid else { throw HueError.invalid }
        return try HueJSON.single(await api(id.path), id: id)
    }

    func set(_ edit: Patch, for target: Target) async throws {
        guard target.valid else { throw HueError.invalid }
        _ = try await api(target.writePath, edit: edit)
    }
}
