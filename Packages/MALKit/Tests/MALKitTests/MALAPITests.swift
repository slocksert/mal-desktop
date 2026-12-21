import Foundation
import Testing
@testable import MALKit

private let now = Date(timeIntervalSince1970: 1_800_000_000)
private let valid = OAuthToken(accessToken: "acc", refreshToken: "ref", expiresAt: now.addingTimeInterval(3600))
private let tokenJSON = #"{"token_type":"Bearer","expires_in":3600,"access_token":"new","refresh_token":"ref2"}"#

private func makeAPI(_ http: MockHTTP, token: OAuthToken? = valid) -> (MALAPI, InMemoryTokenStore) {
    let store = InMemoryTokenStore(token)
    let oauth = OAuthClient(config: .init(clientID: "cid"), http: http, now: { now })
    return (MALAPI(oauth: oauth, tokens: store, http: http, now: { now }), store)
}

@Test func fetchLibraryFollowsPaging() async throws {
    let http = MockHTTP()
    http.stub("GET", "/v2/users/@me/animelist", data: try fixture("animelist_page1"))
    http.stub("GET", "/v2/users/@me/animelist", data: try fixture("animelist_page2"))
    let (api, _) = makeAPI(http)
    let entries = try await api.fetchLibrary()
    #expect(entries.count == 3)
    #expect(http.requests.count == 2)
    #expect(http.requests[1].url?.absoluteString == "https://api.myanimelist.net/v2/users/@me/animelist?offset=2&fields=list_status&limit=2")
    let q = URLComponents(url: http.requests[0].url!, resolvingAgainstBaseURL: false)!.queryItems!.dict
    #expect(q["limit"] == "1000" && q["nsfw"] == "true")
    #expect(q["fields"] == "list_status{num_times_rewatched},num_episodes,main_picture,broadcast,status,start_date,start_season,media_type,alternative_titles,mean")
    #expect(http.requests[0].value(forHTTPHeaderField: "Authorization") == "Bearer acc")
}

@Test func updateSendsOnlyGivenFields() async throws {
    let http = MockHTTP()
    http.stub("PATCH", "/v2/anime/52991/my_list_status",
              json: #"{"status":"watching","score":9,"num_episodes_watched":9,"is_rewatching":false,"updated_at":"2026-12-21T10:00:00+00:00"}"#)
    let (api, _) = makeAPI(http)
    let status = try await api.updateListStatus(animeID: 52991, status: nil, watched: 9, score: nil)
    #expect(String(data: http.requests[0].httpBody!, encoding: .utf8) == "num_watched_episodes=9")
    #expect(status.watched == 9 && status.status == .watching)
}

@Test func expiredTokenRefreshesBeforeRequest() async throws {
    let http = MockHTTP()
    http.stub("POST", "/v1/oauth2/token", json: tokenJSON)
    http.stub("DELETE", "/v2/anime/1/my_list_status")
    let (api, store) = makeAPI(http, token: OAuthToken(accessToken: "acc", refreshToken: "ref", expiresAt: now))
    try await api.removeFromList(animeID: 1)
    #expect(http.requests.map(\.httpMethod) == ["POST", "DELETE"])
    #expect(http.requests[1].value(forHTTPHeaderField: "Authorization") == "Bearer new")
    #expect(try store.load()?.accessToken == "new")
}

@Test func unauthorizedRetriesOnceAfterRefresh() async throws {
    let http = MockHTTP()
    http.stub("DELETE", "/v2/anime/1/my_list_status", status: 401)
    http.stub("POST", "/v1/oauth2/token", json: tokenJSON)
    http.stub("DELETE", "/v2/anime/1/my_list_status")
    let (api, store) = makeAPI(http)
    try await api.removeFromList(animeID: 1)
    #expect(http.requests.map(\.httpMethod) == ["DELETE", "POST", "DELETE"])
    #expect(try store.load()?.refreshToken == "ref2")
}

@Test func refreshFailureClearsTokensAndThrowsUnauthorized() async throws {
    let http = MockHTTP()
    http.stub("DELETE", "/v2/anime/1/my_list_status", status: 401)
    http.stub("POST", "/v1/oauth2/token", status: 400)
    let (api, store) = makeAPI(http)
    await #expect(throws: MALError.unauthorized) { try await api.removeFromList(animeID: 1) }
    #expect(try store.load() == nil)
}

@Test func missingTokenThrowsUnauthorized() async {
    let (api, _) = makeAPI(MockHTTP(), token: nil)
    await #expect(throws: MALError.unauthorized) { try await api.fetchLibrary() }
}

@Test func shortSearchSkipsRequest() async throws {
    let http = MockHTTP()
    let (api, _) = makeAPI(http)
    #expect(try await api.search(" ab ").isEmpty)
    #expect(http.requests.isEmpty)
}

@Test func searchSendsQueryAndFields() async throws {
    let http = MockHTTP()
    http.stub("GET", "/v2/anime", data: try fixture("search"))
    let (api, _) = makeAPI(http)
    let results = try await api.search("chainsaw")
    #expect(results.count == 2)
    let q = URLComponents(url: http.requests[0].url!, resolvingAgainstBaseURL: false)!.queryItems!.dict
    #expect(q == ["q": "chainsaw", "limit": "10", "fields": "num_episodes,main_picture,mean,media_type,start_season,start_date,broadcast,status,alternative_titles,my_list_status{num_times_rewatched}"])
}

@Test func topRatedRequestsOverallRankingInOrder() async throws {
    let http = MockHTTP()
    http.stub("GET", "/v2/anime/ranking", data: try fixture("ranking"))
    let (api, _) = makeAPI(http)
    let results = try await api.topRated()
    #expect(results.map(\.id) == [52991, 5114])
    #expect(results[0].anime.englishTitle == "Frieren: Beyond Journey's End")
    #expect(results[0].inList == nil)
    #expect(results[1].inList == .completed)
    let url = http.requests[0].url!
    #expect(url.path == "/v2/anime/ranking")
    let q = URLComponents(url: url, resolvingAgainstBaseURL: false)!.queryItems!.dict
    #expect(q == ["ranking_type": "all", "limit": "30", "fields": "num_episodes,main_picture,mean,media_type,start_season,start_date,broadcast,status,alternative_titles,my_list_status{num_times_rewatched}"])
}

@Test func removeTreats404AsSuccess() async throws {
    let http = MockHTTP()
    http.stub("DELETE", "/v2/anime/1/my_list_status", status: 404)
    let (api, _) = makeAPI(http)
    try await api.removeFromList(animeID: 1)
}

final class SleepLog: @unchecked Sendable {
    private let lock = NSLock()
    private var values: [Duration] = []
    var all: [Duration] { lock.withLock { values } }
    func add(_ d: Duration) { lock.withLock { values.append(d) } }
}

private func makeRateLimitedAPI(_ http: MockHTTP, _ log: SleepLog) -> MALAPI {
    let oauth = OAuthClient(config: .init(clientID: "cid"), http: http, now: { now })
    return MALAPI(oauth: oauth, tokens: InMemoryTokenStore(valid), http: http, now: { now }, sleep: { log.add($0) })
}

@Test func rateLimitMapsTo429AfterRetries() async {
    let http = MockHTTP()
    for _ in 0..<3 { http.stub("GET", "/v2/anime", status: 429) }
    let log = SleepLog()
    await #expect(throws: MALError.rateLimited) { try await makeRateLimitedAPI(http, log).search("chainsaw") }
    #expect(log.all == [.seconds(1), .seconds(2)])
    #expect(http.requests.count == 3)
}

@Test func rateLimitRetriesThenSucceeds() async throws {
    let http = MockHTTP()
    http.stub("GET", "/v2/anime", status: 429)
    http.stub("GET", "/v2/anime", data: try fixture("search"))
    let log = SleepLog()
    let results = try await makeRateLimitedAPI(http, log).search("chainsaw")
    #expect(results.count == 2)
    #expect(log.all == [.seconds(1)])
}

@Test func networkErrorMapsToNetwork() async {
    let http = MockHTTP()
    http.failWith = URLError(.notConnectedToInternet)
    let (api, _) = makeAPI(http)
    await #expect(throws: MALError.network) { try await api.search("chainsaw") }
}
