import Foundation
@testable import MALKit

final class MockHTTP: HTTPClient, @unchecked Sendable {
    struct Stub {
        let method: String?
        let pathPrefix: String
        let status: Int
        let body: Data
    }

    private let lock = NSLock()
    private var stubs: [Stub] = []
    private(set) var log: [URLRequest] = []
    var failWith: URLError?
    var delayNanos: UInt64 = 0
    var onRequest: (@Sendable (URLRequest) -> Void)?

    func stub(_ method: String? = nil, _ pathPrefix: String, status: Int = 200, json: String = "{}") {
        stub(method, pathPrefix, status: status, data: Data(json.utf8))
    }

    func stub(_ method: String? = nil, _ pathPrefix: String, status: Int = 200, data: Data) {
        lock.withLock { stubs.append(Stub(method: method, pathPrefix: pathPrefix, status: status, body: data)) }
    }

    var requests: [URLRequest] { lock.withLock { log } }

    func send(_ request: URLRequest) async throws -> (Data, HTTPURLResponse) {
        let stub: Stub? = lock.withLock {
            log.append(request)
            guard let i = stubs.firstIndex(where: {
                ($0.method == nil || $0.method == request.httpMethod) && request.url!.path.hasPrefix($0.pathPrefix)
            }) else { return nil }
            return stubs.remove(at: i)
        }
        onRequest?(request)
        if delayNanos > 0 { try? await Task.sleep(nanoseconds: delayNanos) }
        if let failWith { throw failWith }
        guard let stub else { throw URLError(.resourceUnavailable) }
        let response = HTTPURLResponse(url: request.url!, statusCode: stub.status, httpVersion: nil, headerFields: nil)!
        return (stub.body, response)
    }
}

extension URLRequest {
    var formBody: [String: String] {
        guard let body = httpBody, let s = String(data: body, encoding: .utf8) else { return [:] }
        var c = URLComponents()
        c.percentEncodedQuery = s
        return Dictionary(uniqueKeysWithValues: (c.queryItems ?? []).map { ($0.name, $0.value ?? "") })
    }
}

extension Array where Element == URLQueryItem {
    var dict: [String: String] { Dictionary(uniqueKeysWithValues: map { ($0.name, $0.value ?? "") }) }
}
