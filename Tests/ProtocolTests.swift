import Foundation

/// A session-local protocol catches every request. Even a failed test cannot reach a real lamp.
private final class FixtureProtocol: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    private func payload() -> [String: Any] {
        var body = request.httpBody ?? Data()
        if let stream = request.httpBodyStream {
            stream.open()
            defer { stream.close() }
            var buffer = [UInt8](repeating: 0, count: 256)
            while stream.hasBytesAvailable {
                let count = stream.read(&buffer, maxLength: buffer.count)
                if count <= 0 { break }
                body.append(contentsOf: buffer.prefix(count))
            }
        }
        return (try? JSONSerialization.jsonObject(with: body)) as? [String: Any] ?? [:]
    }

    override func startLoading() {
        guard let url = request.url, url.scheme == "https",
              request.value(forHTTPHeaderField: "Content-Type") == "application/json" else {
            client?.urlProtocol(self, didFailWithError: URLError(.badURL))
            return
        }
        if url.host == "192.0.2.1" {
            client?.urlProtocol(self, didFailWithError: URLError(.timedOut))
            return
        }
        let lamp = #"{"name":"Desk","state":{"on":true,"bri":210,"reachable":true}}"#
        var status = 200
        let reply: String
        switch (request.httpMethod, url.path) {
        case ("POST", "/api") where payload()["devicetype"] as? String == "office_lamp#mac":
            reply = url.host == "waiting.local" ? #"[{"error":{"type":101}}]"#
                                                : #"[{"success":{"username":"fixture"}}]"#
        case ("GET", "/api/fixture/lights"): reply = #"{"1":\#(lamp)}"#
        case ("GET", "/api/fixture/groups"):
            reply = #"{"1":{"name":"Office","type":"Room","lights":["1"],"state":{"any_on":true},"action":{"bri":210}}}"#
        case ("GET", "/api/fixture/lights/1"): reply = lamp
        case ("GET", "/api/fixture/lights/2"): reply = #"[{"error":{"type":3}}]"#
        case ("GET", "/api/revoked/lights"): status = 403; reply = "{}"
        case ("PUT", "/api/fixture/lights/1/state"):
            reply = payload() as? [String: Bool] == ["on": false]
                ? #"[{"success":{"/lights/1/state/on":false}}]"# : "[]"
        case ("PUT", "/api/fixture/groups/1/action"):
            let body = payload()
            reply = body.count == 2 && body["on"] as? Bool == true && body["bri"] as? Int == 127
                ? #"[{"success":{"/groups/1/action/bri":127}},{"success":{"/groups/1/action/on":true}}]"# : "[]"
        default: status = 400; reply = "{}"
        }
        let response = HTTPURLResponse(url: url, statusCode: status, httpVersion: "HTTP/1.1", headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        client?.urlProtocol(self, didLoad: Data(reply.utf8))
        client?.urlProtocolDidFinishLoading(self)
    }
}

extension Tests {
    static func protocolChecks() async throws {
        @MainActor func make(_ host: String, key: String? = nil) -> Bridge {
            let config = URLSessionConfiguration.ephemeral
            config.protocolClasses = [FixtureProtocol.self]
            let address = Address(host: host, ip: nil, id: "0000000000000001")
            return Bridge(address: address, key: key, configuration: config)
        }
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [FixtureProtocol.self]
        let moved = Bridge(address: Address(host: "paired.local", ip: "192.0.2.1", id: "0000000000000001"),
                           key: "fixture", configuration: config)
        _ = try await moved.fetch()
        check(moved.address.ip == nil && moved.address.host == "paired.local", "remember a successful fallback")
        let service = make("paired.local")
        let key = try await service.register()
        check(key == "fixture", "registration")
        let result = try await service.fetch()
        check(result.map(\.name) == ["Desk", "Office"], "inventory requests")
        check(try await service.light(result[0].id).bri == 210, "direct shortcut GET")
        try await service.set(Patch(on: false), for: result[0].id)
        try await service.set(.brightness(50), for: result[1].id)
        do {
            _ = try await make("waiting.local").register()
            check(false, "pair before link")
        } catch { check(error as? HueError == .linkButton, "wait for link") }
        do {
            _ = try await make("paired.local", key: "revoked").fetch()
            check(false, "revoked")
        } catch { check(error as? HueError == .unauthorized, "expired access") }
        do {
            _ = try await service.light(Target(kind: .light, id: "2"))
            check(false, "missing light")
        } catch { check(error as? HueError == .missing, "deleted shortcut") }
        do {
            try await service.set(.brightness(50), for: Target(kind: .group, id: "../1"))
            check(false, "invalid ID")
        } catch { check(error as? HueError == .invalid, "invalid resource refused before request") }
    }
}
