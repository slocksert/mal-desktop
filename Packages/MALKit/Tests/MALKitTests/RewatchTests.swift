import Foundation
import Testing
@testable import MALKit

private func rewatching(id: Int = 1, watched: Int, total: Int, times: Int = 0, active: Bool = true) -> LibraryEntry {
    var e = entry(id: id, watched: watched, total: total, status: .completed)
    e.list.isRewatching = active
    e.list.timesRewatched = times
    return e
}

@MainActor private func makeStore(_ entries: [LibraryEntry]) async throws -> (LibraryStore, MockLibraryService) {
    let cache = CacheStore(directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
    try cache.save(LibrarySnapshot(entries: entries, syncedAt: Date(timeIntervalSince1970: 0)))
    let service = MockLibraryService()
    await service.seed(entries)
    return (LibraryStore(service: service, cache: cache, now: { Date(timeIntervalSince1970: 1_800_000_000) }), service)
}

@Test func listDecodesRewatchState() throws {
    let json = #"{"data":[{"node":{"id":1,"title":"A","num_episodes":12},"list_status":{"status":"completed","score":8,"num_episodes_watched":5,"is_rewatching":true,"num_times_rewatched":2,"updated_at":"2026-12-20T10:00:00+00:00"}}]}"#
    let list = try JSONDecoder.mal.decode(AnimeListPageDTO.self, from: Data(json.utf8)).entries()[0].list
    #expect(list.isRewatching && list.timesRewatched == 2 && list.status == .completed)
    #expect(list.shelf == .watching)
}

@Test func listWithoutRewatchFieldsDefaultsToNotRewatching() throws {
    let json = #"{"data":[{"node":{"id":1,"title":"A"},"list_status":{"status":"completed","score":8,"num_episodes_watched":12,"updated_at":"2026-12-20T10:00:00+00:00"}}]}"#
    let list = try JSONDecoder.mal.decode(AnimeListPageDTO.self, from: Data(json.utf8)).entries()[0].list
    #expect(!list.isRewatching && list.timesRewatched == 0 && list.shelf == .completed)
}

@Test func cacheWrittenBeforeRewatchSupportStillLoads() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    let cache = CacheStore(directory: dir)
    try cache.save(LibrarySnapshot(entries: [entry(watched: 3, total: 12)], syncedAt: Date(timeIntervalSince1970: 0)))
    let file = try #require(FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil).first { $0.pathExtension == "json" })
    var text = try String(contentsOf: file, encoding: .utf8)
    for key in ["isRewatching", "timesRewatched"] {
        text = text.replacingOccurrences(of: #","\#(key)":[a-z0-9]+"#, with: "", options: .regularExpression)
            .replacingOccurrences(of: #""\#(key)":[a-z0-9]+,"#, with: "", options: .regularExpression)
    }
    #expect(!text.contains("Rewatch"))
    try Data(text.utf8).write(to: file)
    let loaded = try #require(cache.load())
    #expect(loaded.entries.first?.list.watched == 3)
    #expect(loaded.entries.first?.list.isRewatching == false)
}

@Test func fetchAsksForRewatchCount() async throws {
    let http = MockHTTP()
    http.stub("GET", "/v2/users/@me/animelist", json: #"{"data":[]}"#)
    let api = MALAPI(oauth: OAuthClient(config: .init(clientID: "cid"), http: http),
                     tokens: InMemoryTokenStore(OAuthToken(accessToken: "a", refreshToken: "r", expiresAt: .distantFuture)), http: http)
    _ = try await api.fetchLibrary()
    let fields = URLComponents(url: http.requests[0].url!, resolvingAgainstBaseURL: false)!.queryItems!.dict["fields"]!
    #expect(fields.hasPrefix("list_status{num_times_rewatched},"))
}

@Test func updateSendsRewatchFields() async throws {
    let http = MockHTTP()
    http.stub("PATCH", "/v2/anime/1/my_list_status",
              json: #"{"status":"completed","score":8,"num_episodes_watched":12,"is_rewatching":false,"num_times_rewatched":3,"updated_at":"2026-12-21T10:00:00+00:00"}"#)
    let api = MALAPI(oauth: OAuthClient(config: .init(clientID: "cid"), http: http),
                     tokens: InMemoryTokenStore(OAuthToken(accessToken: "a", refreshToken: "r", expiresAt: .distantFuture)), http: http)
    let result = try await api.updateListStatus(animeID: 1, ListChange(status: .completed, watched: 12, isRewatching: false, timesRewatched: 3))
    #expect(String(data: http.requests[0].httpBody!, encoding: .utf8) == "status=completed&num_watched_episodes=12&is_rewatching=false&num_times_rewatched=3")
    #expect(result.timesRewatched == 3 && !result.isRewatching)
}

@MainActor @Test func startRewatchMovesCompletedAnimeToWatching() async throws {
    let (store, service) = try await makeStore([entry(id: 1, watched: 12, total: 12, status: .completed)])
    await store.startRewatch(animeID: 1)
    let list = try #require(store.entry(id: 1)?.list)
    #expect(list.isRewatching && list.watched == 0 && list.status == .completed)
    #expect(store.entries(in: .watching).map(\.id) == [1])
    #expect(store.entries(in: .completed).isEmpty)
    #expect(await service.updates == [.init(animeID: 1, status: nil, watched: 0, score: nil, isRewatching: true)])
}

@MainActor @Test func startRewatchIgnoresAnimeNotCompleted() async throws {
    let (store, service) = try await makeStore([entry(id: 1, watched: 3, total: 12, status: .watching)])
    await store.startRewatch(animeID: 1)
    #expect(store.entry(id: 1)?.list.isRewatching == false)
    #expect(await service.updates.isEmpty)
}

@MainActor @Test func finishingRewatchCountsItAndReturnsToCompleted() async throws {
    let (store, service) = try await makeStore([rewatching(watched: 11, total: 12, times: 1)])
    await store.incrementEpisode(animeID: 1)
    #expect(store.pendingCompletion == 1)
    await store.complete(animeID: 1, score: nil)
    let list = try #require(store.entry(id: 1)?.list)
    #expect(!list.isRewatching && list.timesRewatched == 2 && list.watched == 12 && list.status == .completed)
    #expect(store.entries(in: .completed).map(\.id) == [1])
    #expect(await service.updates.last == .init(animeID: 1, status: .completed, watched: 12, score: nil, isRewatching: false, timesRewatched: 2))
}

@MainActor @Test func stopRewatchRestoresFullProgress() async throws {
    let (store, service) = try await makeStore([rewatching(watched: 5, total: 12, times: 1)])
    await store.stopRewatch(animeID: 1)
    let list = try #require(store.entry(id: 1)?.list)
    #expect(!list.isRewatching && list.watched == 12 && list.timesRewatched == 1)
    #expect(await service.updates == [.init(animeID: 1, status: nil, watched: 12, score: nil, isRewatching: false)])
}

@Test func rewatchLabels() {
    #expect(Labels.rewatching(locale: pt) == "Reassistindo")
    #expect(Labels.rewatching(locale: en) == "Rewatching")
    #expect(Labels.timesRewatched(2, locale: pt) == "Reassistido 2×")
    #expect(Labels.timesRewatched(2, locale: en) == "Rewatched 2×")
}

@MainActor @Test func serverReplyWithoutRewatchCountKeepsKnownCount() async throws {
    let local = rewatching(watched: 5, total: 12, times: 3)
    let cache = CacheStore(directory: FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString))
    try cache.save(LibrarySnapshot(entries: [local], syncedAt: Date(timeIntervalSince1970: 0)))
    let service = MockLibraryService()
    await service.seed([rewatching(watched: 5, total: 12, times: 0)])
    let store = LibraryStore(service: service, cache: cache, now: { Date(timeIntervalSince1970: 1_800_000_000) })
    await store.incrementEpisode(animeID: 1)
    #expect(store.entry(id: 1)?.list.timesRewatched == 3)
}
