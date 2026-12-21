import Foundation
import Testing
@testable import MALKit

private let t0 = Date(timeIntervalSince1970: 1_800_000_000)
private let tokenJSON = #"{"token_type":"Bearer","expires_in":2678400,"access_token":"a","refresh_token":"r"}"#

@Test func verifierIsValidPKCE() {
    let v = PKCE.makeVerifier()
    #expect(v.count == 128)
    #expect(v.allSatisfy { "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~".contains($0) })
    #expect(PKCE.makeVerifier() != v)
}

@Test func authorizationURLHasPlainChallenge() {
    let u = OAuthClient(config: .init(clientID: "cid"), http: MockHTTP()).authorizationURL(verifier: "v", state: "s")
    let q = URLComponents(url: u, resolvingAgainstBaseURL: false)!.queryItems!.dict
    #expect(u.host == "myanimelist.net" && u.path == "/v1/oauth2/authorize")
    #expect(q == ["response_type": "code", "client_id": "cid", "code_challenge": "v", "code_challenge_method": "plain",
                  "state": "s", "redirect_uri": "maldesktop://oauth/callback"])
}

@Test func exchangePostsFormAndComputesExpiry() async throws {
    let http = MockHTTP()
    http.stub("POST", "/v1/oauth2/token", json: tokenJSON)
    let token = try await OAuthClient(config: .init(clientID: "cid"), http: http, now: { t0 }).exchange(code: "c", verifier: "v")
    let req = try #require(http.requests.first)
    #expect(req.url?.absoluteString == "https://myanimelist.net/v1/oauth2/token")
    #expect(req.value(forHTTPHeaderField: "Content-Type") == "application/x-www-form-urlencoded")
    #expect(req.formBody == ["client_id": "cid", "grant_type": "authorization_code", "code": "c", "code_verifier": "v",
                             "redirect_uri": "maldesktop://oauth/callback"])
    #expect(token == OAuthToken(accessToken: "a", refreshToken: "r", expiresAt: t0.addingTimeInterval(2_678_400)))
}

@Test func refreshPostsRefreshGrant() async throws {
    let http = MockHTTP()
    http.stub("POST", "/v1/oauth2/token", json: tokenJSON)
    let old = OAuthToken(accessToken: "old", refreshToken: "r0", expiresAt: t0)
    let token = try await OAuthClient(config: .init(clientID: "cid"), http: http, now: { t0 }).refresh(old)
    #expect(http.requests.first?.formBody == ["grant_type": "refresh_token", "refresh_token": "r0", "client_id": "cid"])
    #expect(token.accessToken == "a")
}

@Test func refreshRejectedThrowsUnauthorized() async {
    let http = MockHTTP()
    http.stub("POST", "/v1/oauth2/token", status: 400, json: #"{"error":"invalid_grant"}"#)
    let old = OAuthToken(accessToken: "old", refreshToken: "r0", expiresAt: t0)
    await #expect(throws: MALError.unauthorized) {
        try await OAuthClient(config: .init(clientID: "cid"), http: http).refresh(old)
    }
}

@Test func inMemoryStoreRoundTrip() throws {
    let store = InMemoryTokenStore()
    let token = OAuthToken(accessToken: "a", refreshToken: "r", expiresAt: t0)
    try store.save(token)
    #expect(try store.load() == token)
    try store.clear()
    #expect(try store.load() == nil)
}
