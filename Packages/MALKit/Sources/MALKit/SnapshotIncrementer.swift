import Foundation

/// +1 against the shared snapshot, used by the widget: writes optimistically, runs one update at a time.
public actor SnapshotIncrementer {
    private let cache: CacheStore
    private let service: LibraryService
    private let now: @Sendable () -> Date
    private var last: Task<Void, Error>?

    public init(cache: CacheStore, service: LibraryService, now: @escaping @Sendable () -> Date = { Date() }) {
        self.cache = cache
        self.service = service
        self.now = now
    }

    public func increment(animeID: Int) async throws {
        let previous = last
        let task = Task {
            _ = await previous?.result
            try await self.run(animeID)
        }
        last = task
        try await task.value
    }

    private func run(_ animeID: Int) async throws {
        guard let snapshot = cache.load(), let entry = snapshot.entries.first(where: { $0.id == animeID }) else { return }
        let total = entry.anime.numEpisodes
        guard total == 0 || entry.list.watched < total else { return }
        var optimistic = entry.list
        optimistic.watched += 1
        optimistic.updatedAt = now()
        try cache.save(snapshot.applying(animeID: animeID, list: optimistic))
        do {
            var server = try await service.updateListStatus(animeID: animeID, ListChange(watched: optimistic.watched))
            server.timesRewatched = max(server.timesRewatched, entry.list.timesRewatched)
            try cache.save((cache.load() ?? snapshot).applying(animeID: animeID, list: server))
        } catch {
            try? cache.save((cache.load() ?? snapshot).applying(animeID: animeID, list: entry.list))
            throw error
        }
    }
}
