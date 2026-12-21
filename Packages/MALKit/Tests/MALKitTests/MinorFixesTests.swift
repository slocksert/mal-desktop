import Foundation
import Testing
@testable import MALKit

private let now = Date(timeIntervalSince1970: 1_800_000_000)

@MainActor @Test func deactivatedStoreDoesNotPersist() async throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let cache = CacheStore(directory: dir)
    let service = MockLibraryService()
    await service.set(delayNanos: 50_000_000)
    await service.set(library: [entry(id: 1, watched: 1, total: 12)])
    let store = LibraryStore(service: service, cache: cache, now: { now })
    let refresh = Task { await store.refresh() }
    await Task.yield()
    store.deactivate()
    cache.clear()
    await refresh.value
    #expect(cache.load() == nil)
}

@MainActor @Test func failedUpdateDropsQueuedTapsForThatAnime() async throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let cache = CacheStore(directory: dir)
    try cache.save(LibrarySnapshot(entries: [entry(id: 1, watched: 5, total: 12)], syncedAt: now))
    let service = MockLibraryService()
    await service.set(delayNanos: 30_000_000)
    await service.set(error: .network)
    let store = LibraryStore(service: service, cache: cache, now: { now })
    async let a: Void = store.incrementEpisode(animeID: 1)
    async let b: Void = store.incrementEpisode(animeID: 1)
    async let c: Void = store.incrementEpisode(animeID: 1)
    _ = await (a, b, c)
    #expect(await service.updates.count == 1)
    #expect(store.entry(id: 1)?.list.watched == 5)
}

@Test func pkceVerifierUsesWholeAlphabetUniformly() {
    var counts: [Character: Int] = [:]
    for _ in 0..<400 { for ch in PKCE.makeVerifier() { counts[ch, default: 0] += 1 } }
    #expect(counts.count == 66)
    let expected = 400.0 * 128 / 66
    #expect(counts.values.allSatisfy { abs(Double($0) - expected) / expected < 0.2 })
}
