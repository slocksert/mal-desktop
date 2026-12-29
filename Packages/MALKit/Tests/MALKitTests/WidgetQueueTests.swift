import Foundation
import Testing
@testable import MALKit

private let now = Date(timeIntervalSince1970: 1_800_000_000)

private func tempDirectory() -> URL {
    FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
}

private func tempCache(_ entries: [LibraryEntry], in dir: URL = tempDirectory()) throws -> CacheStore {
    let cache = CacheStore(directory: dir)
    try cache.save(LibrarySnapshot(entries: entries, syncedAt: Date(timeIntervalSince1970: 0)))
    return cache
}

@Test func queueKeepsLatestWatchedPerAnime() throws {
    let queue = EpisodeQueue(directory: tempDirectory())
    try queue.record(animeID: 1, watched: 6)
    try queue.record(animeID: 2, watched: 3)
    try queue.record(animeID: 1, watched: 7)
    #expect(queue.load() == [1: 7, 2: 3])
}

@Test func queueRemoveDropsOnlyWhatWasSent() throws {
    let queue = EpisodeQueue(directory: tempDirectory())
    try queue.record(animeID: 1, watched: 6)
    try queue.record(animeID: 2, watched: 3)
    let sent = queue.load()
    try queue.record(animeID: 1, watched: 7)
    queue.remove(sent)
    #expect(queue.load() == [1: 7])
}

@Test func queueClearEmptiesIt() throws {
    let queue = EpisodeQueue(directory: tempDirectory())
    try queue.record(animeID: 1, watched: 6)
    queue.clear()
    #expect(queue.load().isEmpty)
}

@Test func widgetIncrementWritesSnapshotAndQueuesWithoutNetwork() async throws {
    let dir = tempDirectory()
    let cache = try tempCache([entry(id: 1, watched: 5, total: 12)], in: dir)
    let queue = EpisodeQueue(directory: dir)
    let inc = SnapshotIncrementer(cache: cache, queue: queue, now: { now })
    try await inc.increment(animeID: 1)
    try await inc.increment(animeID: 1)
    let list = try #require(cache.load()?.entries.first?.list)
    #expect(list.watched == 7 && list.updatedAt == now)
    #expect(queue.load() == [1: 7])
}

@Test func widgetIncrementStopsAtTotal() async throws {
    let dir = tempDirectory()
    let cache = try tempCache([entry(id: 1, watched: 12, total: 12)], in: dir)
    let queue = EpisodeQueue(directory: dir)
    try await SnapshotIncrementer(cache: cache, queue: queue, now: { now }).increment(animeID: 1)
    #expect(cache.load()?.entries.first?.list.watched == 12)
    #expect(queue.load().isEmpty)
}

@MainActor private func makeStore(_ entries: [LibraryEntry]) async throws -> (LibraryStore, MockLibraryService) {
    let service = MockLibraryService()
    await service.seed(entries)
    return (LibraryStore(service: service, cache: try tempCache(entries), now: { now }), service)
}

@MainActor @Test func appSendsQueuedWatchedEvenWhenItAlreadyShowsIt() async throws {
    let (store, service) = try await makeStore([entry(id: 1, watched: 6, total: 12)])
    let sent = await store.sendQueued([1: 6])
    #expect(sent == [1: 6])
    #expect(await service.updates.map(\.watched) == [6])
    #expect(store.entry(id: 1)?.list.watched == 6)
}

@MainActor @Test func failedSendStaysQueued() async throws {
    let (store, service) = try await makeStore([entry(id: 1, watched: 6, total: 12)])
    await service.set(error: .network)
    let sent = await store.sendQueued([1: 6])
    #expect(sent.isEmpty)
}

@MainActor @Test func queuedAnimeNoLongerInListIsDropped() async throws {
    let (store, service) = try await makeStore([entry(id: 1, watched: 6, total: 12)])
    let sent = await store.sendQueued([99: 3])
    #expect(sent == [99: 3])
    #expect(await service.updates.isEmpty)
}

@MainActor @Test func queuedLastEpisodeAsksToComplete() async throws {
    let (store, _) = try await makeStore([entry(id: 1, watched: 12, total: 12)])
    _ = await store.sendQueued([1: 12])
    #expect(store.pendingCompletion == 1)
}
