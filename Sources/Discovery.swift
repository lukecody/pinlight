import Foundation

@MainActor final class Discovery: NSObject, @preconcurrency NetServiceBrowserDelegate, @preconcurrency NetServiceDelegate {
    typealias Found = Address
    private var wanted: String?
    private let browser = NetServiceBrowser()
    private var services: [NetService] = []
    private var cont: CheckedContinuation<Found?, Never>?

    static func find(id: String? = nil, timeout: TimeInterval = 4) async -> Found? {
        let discovery = Discovery()
        discovery.wanted = id
        return await discovery.run(timeout)
    }

    private func run(_ timeout: TimeInterval) async -> Found? {
        await withCheckedContinuation { c in
            DispatchQueue.main.async {
                self.cont = c
                self.browser.delegate = self
                self.browser.searchForServices(ofType: "_hue._tcp.", inDomain: "local.")
                DispatchQueue.main.asyncAfter(deadline: .now() + timeout) { self.finish(nil) }
            }
        }
    }

    private func finish(_ r: Found?) {
        guard let c = cont else { return }
        cont = nil
        browser.stop(); services.forEach { $0.stop() }; services = []
        c.resume(returning: r)
    }

    func netServiceBrowser(_ b: NetServiceBrowser, didFind s: NetService, moreComing: Bool) {
        services.append(s); s.delegate = self; s.resolve(withTimeout: 3)
    }

    func netServiceDidResolveAddress(_ s: NetService) {
        guard let host = s.hostName else { return }
        let txt = s.txtRecordData().map { NetService.dictionary(fromTXTRecord: $0) }
        let id = txt?["bridgeid"].flatMap { String(data: $0, encoding: .utf8) }
        guard let id, Address.validID(id), wanted == nil || wanted?.lowercased() == id.lowercased() else { return }
        let cleanHost = host.hasSuffix(".") ? String(host.dropLast()) : host
        finish(Address(host: cleanHost, ip: Self.ipv4(s.addresses ?? []), id: id.lowercased()))
    }

    static func ipv4(_ addrs: [Data]) -> String? {
        for d in addrs {
            let ip: String? = d.withUnsafeBytes { p in
                guard d.count >= MemoryLayout<sockaddr_in>.size, let sa = p.baseAddress?.assumingMemoryBound(to: sockaddr.self),
                      sa.pointee.sa_family == sa_family_t(AF_INET) else { return nil }
                var buf = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                guard getnameinfo(sa, socklen_t(d.count), &buf, socklen_t(buf.count), nil, 0, NI_NUMERICHOST) == 0
                else { return nil }
                return String(cString: buf)
            }
            if let ip { return ip }
        }
        return nil
    }
}
