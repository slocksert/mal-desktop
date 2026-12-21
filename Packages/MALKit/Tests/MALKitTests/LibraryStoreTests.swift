import Foundation
import Testing
@testable import MALKit

@MainActor
private func makeStore(_ entries: [LibraryEntry], service: MockLibraryService = MockLibraryService(),
                       onChange: @escaping @MainActor () -> Void = {},
                       onUnauthorized: @escaping @MainActor () -> Void = {}) throws -> (LibraryStore, MockLibraryService, CacheStore) {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let cache = CacheStore(directory: dir)
    try cache.save(LibrarySnapshot(entries: entries, syncedAt: Date(timeIntervalSince1970: 0)))
    let store = LibraryStore(service: service, cache: cache, now: { Date(timeIntervalSince1970: 1_800_000_000) },
                             onChange: onChange, onUnauthorized: onUnauthorized)
    return (store, service, cache)
}

@MainActor @Test func incrementIsOptimisticAndPersists() async throws {
    var changes = 0
    let service = MockLibraryService()
    await service.set(delayNanos: 50_000_000)
    let (store, _, cache) = try makeStore([entry(id: 1, watched: 8, total: 28)], service: service, onChange: { changes += 1 })
    let task = Task { await store.incrementEpisode(animeID: 1) }
    await Task.yield()
    #expect(store.entry(id: 1)?.list.watched == 9)
    await task.value
    #expect(cache.load()?.entries.first?.list.watched == 9)
    #expect(changes == 1)
}

@MainActor @Test func incrementFailureReverts() async throws {
    let service = MockLibraryService()
    await service.set(error: .network)
    let (store, _, cache) = try makeStore([entry(id: 1, watched: 8, total: 28)], service: service)
    await store.incrementEpisode(animeID: 1)
    #expect(store.entry(id: 1)?.list.watched == 8)
    #expect(store.errorMessage == LibraryStore.updateFailedMessage)
    #expect(cache.load()?.entries.first?.list.watched == 8)
}

@MainActor @Test func concurrentIncrementsAreSerialized() async throws {
    let service = MockLibraryService()
    await service.set(delayNanos: 30_000_000)
    let (store, _, _) = try makeStore([entry(id: 1, watched: 8, total: 28)], service: service)
    async let a: Void = store.incrementEpisode(animeID: 1)
    async let b: Void = store.incrementEpisode(animeID: 1)
    _ = await (a, b)
    #expect(await service.updates.map(\.watched) == [9, 10])
    #expect(await service.maxInFlight == 1)
    #expect(store.entry(id: 1)?.list.watched == 10)
}

@MainActor @Test func reachingLastEpisodePromptsCompletion() async throws {
    let (store, _, _) = try makeStore([entry(id: 1, watched: 10, total: 11)])
    await store.incrementEpisode(animeID: 1)
    #expect(store.pendingCompletion == 1)
}

@MainActor @Test func incrementWithUnknownTotalNeverPromptsCompletion() async throws {
    let (store, _, _) = try makeStore([entry(id: 1, watched: 10, total: 0)])
    await store.incrementEpisode(animeID: 1)
    #expect(store.entry(id: 1)?.list.watched == 11)
    #expect(store.pendingCompletion == nil)
}

@MainActor @Test func incrementStopsAtTotal() async throws {
    let (store, service, _) = try makeStore([entry(id: 1, watched: 11, total: 11)])
    await store.incrementEpisode(animeID: 1)
    #expect(store.entry(id: 1)?.list.watched == 11)
    #expect(await service.updates.isEmpty)
}

@MainActor @Test func unauthorizedCallsOnUnauthorized() async throws {
    var fired = false
    let service = MockLibraryService()
    await service.set(error: .unauthorized)
    let (store, _, _) = try makeStore([entry(id: 1, watched: 8, total: 28)], service: service, onUnauthorized: { fired = true })
    await store.incrementEpisode(animeID: 1)
    #expect(fired)
    #expect(store.errorMessage == nil)
}

@MainActor @Test func entriesInStatusSortedByUpdatedAt() throws {
    let (store, _, _) = try makeStore([
        entry(id: 1, watched: 1, total: 12, updatedAt: Date(timeIntervalSince1970: 10)),
        entry(id: 2, watched: 1, total: 12, updatedAt: Date(timeIntervalSince1970: 30)),
        entry(id: 3, watched: 1, total: 12, status: .completed, updatedAt: Date(timeIntervalSince1970: 50)),
    ])
    #expect(store.entries(in: .watching).map(\.id) == [2, 1])
}

@MainActor @Test func refreshReplacesEntries() async throws {
    var changes = 0
    let service = MockLibraryService()
    await service.set(library: [entry(id: 7, watched: 1, total: 12)])
    let (store, _, cache) = try makeStore([entry(id: 1, watched: 8, total: 28)], service: service, onChange: { changes += 1 })
    await store.refresh()
    #expect(store.entries.map(\.id) == [7])
    #expect(store.syncedAt == Date(timeIntervalSince1970: 1_800_000_000))
    #expect(cache.load()?.entries.map(\.id) == [7])
    #expect(changes == 1)
}

@MainActor @Test func refreshFailureKeepsCache() async throws {
    let service = MockLibraryService()
    await service.set(error: .network)
    let (store, _, _) = try makeStore([entry(id: 1, watched: 8, total: 28), entry(id: 2, watched: 1, total: 12)], service: service)
    await store.refresh()
    #expect(store.entries.count == 2)
    #expect(store.errorMessage == LibraryStore.offlineMessage)
}

@MainActor @Test func completeSetsStatusAndWatched() async throws {
    let (store, service, _) = try makeStore([entry(id: 1, watched: 10, total: 11)])
    store.pendingCompletion = 1
    await store.complete(animeID: 1, score: 9)
    #expect(await service.updates == [.init(animeID: 1, status: .completed, watched: 11, score: 9)])
    #expect(store.entry(id: 1)?.list.status == .completed)
    #expect(store.pendingCompletion == nil)
}

@MainActor @Test func setStatusAndScore() async throws {
    let (store, service, _) = try makeStore([entry(id: 1, watched: 3, total: 12)])
    await store.setStatus(animeID: 1, .onHold)
    await store.setScore(animeID: 1, 7)
    #expect(await service.updates == [.init(animeID: 1, status: .onHold, watched: nil, score: nil),
                                      .init(animeID: 1, status: nil, watched: nil, score: 7)])
}

@MainActor @Test func addThenRemove() async throws {
    let (store, service, _) = try makeStore([])
    let anime = Anime(id: 5, title: "Mononoke", numEpisodes: 12)
    await store.add(anime)
    #expect(store.entry(id: 5)?.list.status == .planToWatch)
    #expect(await service.updates == [.init(animeID: 5, status: .planToWatch, watched: nil, score: nil)])
    await store.remove(animeID: 5)
    #expect(store.entry(id: 5) == nil)
    #expect(await service.removed == [5])
}

@MainActor @Test func addFailureRemovesOptimisticEntry() async throws {
    let service = MockLibraryService()
    await service.set(error: .network)
    let (store, _, _) = try makeStore([], service: service)
    await store.add(Anime(id: 5, title: "Mononoke", numEpisodes: 12))
    #expect(store.entry(id: 5) == nil)
}

@MainActor @Test func typingLastEpisodePromptsCompletion() async throws {
    let (store, service, _) = try makeStore([entry(id: 1, watched: 3, total: 64)])
    await store.setWatched(animeID: 1, to: 64)
    #expect(store.entry(id: 1)?.list.watched == 64)
    #expect(await service.updates.map(\.watched) == [64])
    #expect(store.pendingCompletion == 1)
}

@MainActor @Test func typingPastTotalClampsAndPromptsCompletion() async throws {
    let (store, _, _) = try makeStore([entry(id: 1, watched: 3, total: 64)])
    await store.setWatched(animeID: 1, to: 99)
    #expect(store.entry(id: 1)?.list.watched == 64)
    #expect(store.pendingCompletion == 1)
}

@MainActor @Test func typingMidwayEpisodeDoesNotPrompt() async throws {
    let (store, _, _) = try makeStore([entry(id: 1, watched: 0, total: 64)])
    await store.setWatched(animeID: 1, to: 62)
    #expect(store.entry(id: 1)?.list.watched == 62)
    #expect(store.pendingCompletion == nil)
}
