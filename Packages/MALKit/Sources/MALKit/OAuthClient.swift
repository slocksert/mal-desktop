import Foundation

public struct OAuthConfig: Sendable {
    public var clientID: String
    public var redirectURI: URL

    public init(clientID: String, redirectURI: URL = URL(string: "maldesktop://oauth/callback")!) {
        self.clientID = clientID
        self.redirectURI = redirectURI
    }
}

public struct OAuthClient: Sendable {
    static let authorizeURL = URL(string: "https://myanimelist.net/v1/oauth2/authorize")!
    static let tokenURL = URL(string: "https://myanimelist.net/v1/oauth2/token")!

    public let config: OAuthConfig
    private let http: HTTPClient
    private let now: @Sendable () -> Date

    public init(config: OAuthConfig, http: HTTPClient, now: @escaping @Sendable () -> Date = { Date() }) {
        self.config = config
        self.http = http
        self.now = now
    }

    public func authorizationURL(verifier: String, state: String) -> URL {
        var c = URLComponents(url: Self.authorizeURL, resolvingAgainstBaseURL: false)!
        c.queryItems = [
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "client_id", value: config.clientID),
            URLQueryItem(name: "code_challenge", value: verifier),
            URLQueryItem(name: "code_challenge_method", value: "plain"),
            URLQueryItem(name: "state", value: state),
            URLQueryItem(name: "redirect_uri", value: config.redirectURI.absoluteString),
        ]
        return c.url!
    }

    public func exchange(code: String, verifier: String) async throws -> OAuthToken {
        try await requestToken([
            ("client_id", config.clientID),
            ("grant_type", "authorization_code"),
            ("code", code),
            ("code_verifier", verifier),
            ("redirect_uri", config.redirectURI.absoluteString),
        ])
    }

    public func refresh(_ token: OAuthToken) async throws -> OAuthToken {
        try await requestToken([
            ("grant_type", "refresh_token"),
            ("refresh_token", token.refreshToken),
            ("client_id", config.clientID),
        ])
    }

    private struct TokenResponse: Decodable {
        let accessToken: String
        let refreshToken: String
        let expiresIn: Double
    }

    private func requestToken(_ fields: [(String, String)]) async throws -> OAuthToken {
        var req = URLRequest(url: Self.tokenURL)
        req.httpMethod = "POST"
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        req.httpBody = Form.encode(fields)
        let (data, response) = try await http.perform(req)
        switch response.statusCode {
        case 200..<300: break
        case 400, 401: throw MALError.unauthorized
        case 429: throw MALError.rateLimited
        default: throw MALError.http(response.statusCode)
        }
        guard let body = try? JSONDecoder.mal.decode(TokenResponse.self, from: data) else { throw MALError.decoding }
        return OAuthToken(accessToken: body.accessToken, refreshToken: body.refreshToken,
                          expiresAt: now().addingTimeInterval(body.expiresIn))
    }
}
