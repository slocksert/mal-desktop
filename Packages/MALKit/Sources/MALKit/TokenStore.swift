import Foundation

public struct OAuthToken: Codable, Equatable, Sendable {
    public var accessToken: String
    public var refreshToken: String
    public var expiresAt: Date

    public init(accessToken: String, refreshToken: String, expiresAt: Date) {
        self.accessToken = accessToken
        self.refreshToken = refreshToken
        self.expiresAt = expiresAt
    }
}

public protocol TokenStore: Sendable {
    func load() throws -> OAuthToken?
    func save(_ token: OAuthToken) throws
    func clear() throws
}

public final class InMemoryTokenStore: TokenStore, @unchecked Sendable {
    private let lock = NSLock()
    private var token: OAuthToken?

    public init(_ token: OAuthToken? = nil) { self.token = token }

    public func load() throws -> OAuthToken? { lock.withLock { token } }
    public func save(_ token: OAuthToken) throws { lock.withLock { self.token = token } }
    public func clear() throws { lock.withLock { token = nil } }
}
