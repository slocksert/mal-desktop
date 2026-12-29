import Foundation

/// +1 from the widget: updates the shared snapshot and queues the new count for the app to send.
public actor SnapshotIncrementer {
    private let cache: CacheStore
    private let queue: EpisodeQueue
    private let now: @Sendable () -> Date

    public init(cache: CacheStore, queue: EpisodeQueue, now: @escaping @Sendable () -> Date = { Date() }) {
        self.cache = cache
        self.queue = queue
        self.now = now
    }

    public func increment(animeID: Int) throws {
        guard let snapshot = cache.load(), let entry = snapshot.entries.first(where: { $0.id == animeID }) else { return }
        let total = entry.anime.numEpisodes
        guard total == 0 || entry.list.watched < total else { return }
        var list = entry.list
        list.watched += 1
        list.updatedAt = now()
        try cache.save(snapshot.applying(animeID: animeID, list: list))
        try queue.record(animeID: animeID, watched: list.watched)
    }
}
