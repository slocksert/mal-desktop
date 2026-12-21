import Foundation
import Testing
@testable import MALKit

private let now = Date(timeIntervalSince1970: 1_800_000_000)

private func tempCache(_ entries: [LibraryEntry]) throws -> CacheStore {
    let cache = CacheStore(directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
    try cache.save(LibrarySnapshot(entries: entries, syncedAt: Date(timeIntervalSince1970: 0)))
    return cache
}

private func bumped(_ cache: CacheStore, id: Int, watched: Int, at date: Date) throws {
    var snap = try #require(cache.load())
    var list = try #require(snap.entries.first { $0.id == id }).list
    list.watched = watched
    list.updatedAt = date
    snap = snap.applying(animeID: id, list: list)
    try cache.save(snap)
}

// Critical 1
@MainActor @Test func reloadPicksUpNewerSnapshotEntries() async throws {
    let cache = try tempCache([entry(id: 1, watched: 5, total: 12, updatedAt: Date(timeIntervalSince1970: 10))])
    let store = LibraryStore(service: MockLibraryService(), cache: cache, now: { now })
    try bumped(cache, id: 1, watched: 7, at: Date(timeIntervalSince1970: 20))
    store.reloadFromCache()
    #expect(store.entry(id: 1)?.list.watched == 7)
    await store.incrementEpisode(animeID: 1)
    #expect(store.entry(id: 1)?.list.watched == 8)
}

@MainActor @Test func persistDoesNotClobberNewerSnapshotEntry() async throws {
    let cache = try tempCache([entry(id: 1, watched: 5, total: 12, updatedAt: Date(timeIntervalSince1970: 10)),
                               entry(id: 2, watched: 1, total: 12, updatedAt: Date(timeIntervalSince1970: 10))])
    let store = LibraryStore(service: MockLibraryService(), cache: cache, now: { now })
    try bumped(cache, id: 1, watched: 7, at: Date(timeIntervalSince1970: 20))
    await store.incrementEpisode(animeID: 2)
    #expect(cache.load()?.entries.first { $0.id == 1 }?.list.watched == 7)
}

// Important 3
@MainActor @Test func refreshKeepsPendingOptimisticValue() async throws {
    let service = MockLibraryService()
    await service.set(delayNanos: 80_000_000)
    await service.set(library: [entry(id: 1, watched: 5, total: 12)])
    let store = LibraryStore(service: service, cache: try tempCache([entry(id: 1, watched: 5, total: 12)]), now: { now })
    let tap = Task { await store.incrementEpisode(animeID: 1) }
    await Task.yield()
    await store.refresh()
    #expect(store.entry(id: 1)?.list.watched == 6)
    await tap.value
}

// Important 2
@Test func concurrentExpiredRequestsRefreshOnce() async throws {
    let http = MockHTTP()
    http.stub("POST", "/v1/oauth2/token", json: #"{"expires_in":3600,"access_token":"new","refresh_token":"r2"}"#)
    http.stub("DELETE", "/v2/anime/1/my_list_status")
    http.stub("DELETE", "/v2/anime/2/my_list_status")
    http.delayNanos = 50_000_000
    let store = InMemoryTokenStore(OAuthToken(accessToken: "old", refreshToken: "r1", expiresAt: now))
    let api = MALAPI(oauth: OAuthClient(config: .init(clientID: "c"), http: http, now: { now }), tokens: store, http: http, now: { now })
    async let a: Void = api.removeFromList(animeID: 1)
    async let b: Void = api.removeFromList(animeID: 2)
    _ = try await (a, b)
    #expect(http.requests.filter { $0.httpMethod == "POST" }.count == 1)
}

@Test func refreshFailureUsesTokenSavedByOtherProcess() async throws {
    let http = MockHTTP()
    let store = InMemoryTokenStore(OAuthToken(accessToken: "old", refreshToken: "r1", expiresAt: now))
    http.stub("POST", "/v1/oauth2/token", status: 400)
    http.stub("DELETE", "/v2/anime/1/my_list_status")
    http.onRequest = { req in
        if req.httpMethod == "POST" { try? store.save(OAuthToken(accessToken: "other", refreshToken: "r9", expiresAt: now + 3600)) }
    }
    let api = MALAPI(oauth: OAuthClient(config: .init(clientID: "c"), http: http, now: { now }), tokens: store, http: http, now: { now })
    try await api.removeFromList(animeID: 1)
    #expect(http.requests.last?.value(forHTTPHeaderField: "Authorization") == "Bearer other")
    #expect(try store.load()?.accessToken == "other")
}

// Important 4 + 5
@Test func snapshotIncrementWritesOptimisticallyThenConfirms() async throws {
    let cache = try tempCache([entry(id: 1, watched: 5, total: 12)])
    let service = MockLibraryService()
    let inc = SnapshotIncrementer(cache: cache, service: service, now: { now })
    try await inc.increment(animeID: 1)
    #expect(await service.updates.map(\.watched) == [6])
    #expect(cache.load()?.entries.first?.list.watched == 6)
}

@Test func snapshotIncrementRollsBackOnFailure() async throws {
    let cache = try tempCache([entry(id: 1, watched: 5, total: 12)])
    let service = MockLibraryService()
    await service.set(error: .network)
    let inc = SnapshotIncrementer(cache: cache, service: service, now: { now })
    await #expect(throws: MALError.network) { try await inc.increment(animeID: 1) }
    #expect(cache.load()?.entries.first?.list.watched == 5)
}

@Test func snapshotConcurrentIncrementsSendSequentialValues() async throws {
    let cache = try tempCache([entry(id: 1, watched: 5, total: 12)])
    let service = MockLibraryService()
    await service.set(delayNanos: 30_000_000)
    let inc = SnapshotIncrementer(cache: cache, service: service, now: { now })
    async let a: Void = inc.increment(animeID: 1)
    async let b: Void = inc.increment(animeID: 1)
    _ = try await (a, b)
    #expect(await service.updates.map(\.watched) == [6, 7])
    #expect(cache.load()?.entries.first?.list.watched == 7)
}

@Test func snapshotIncrementStopsAtTotal() async throws {
    let cache = try tempCache([entry(id: 1, watched: 12, total: 12)])
    let service = MockLibraryService()
    try await SnapshotIncrementer(cache: cache, service: service, now: { now }).increment(animeID: 1)
    #expect(await service.updates.isEmpty)
}
