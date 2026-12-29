import Foundation
import Observation

@MainActor @Observable
public final class LibraryStore {
    public static var updateFailedMessage: String { L10n.string("Couldn't update. Try again.", locale: .current) }
    public static var offlineMessage: String { L10n.string("Can't reach MyAnimeList.", locale: .current) }

    public private(set) var entries: [LibraryEntry]
    public private(set) var syncedAt: Date?
    public private(set) var isRefreshing = false
    public var errorMessage: String?
    public var pendingCompletion: Int?

    @ObservationIgnored private let service: LibraryService
    @ObservationIgnored private let cache: CacheStore
    @ObservationIgnored private let now: @Sendable () -> Date
    @ObservationIgnored private let onChange: @MainActor () -> Void
    @ObservationIgnored private let onUnauthorized: @MainActor () -> Void
    @ObservationIgnored private var confirmed: [Int: LibraryEntry] = [:]
    @ObservationIgnored private var chains: [Int: Task<Void, Never>] = [:]
    @ObservationIgnored private var pending: [Int: Int] = [:]
    @ObservationIgnored private var generation: [Int: Int] = [:]
    @ObservationIgnored private var active = true

    public init(service: LibraryService, cache: CacheStore,
                now: @escaping @Sendable () -> Date = { Date() },
                onChange: @escaping @MainActor () -> Void = {},
                onUnauthorized: @escaping @MainActor () -> Void = {}) {
        self.service = service
        self.cache = cache
        self.now = now
        self.onChange = onChange
        self.onUnauthorized = onUnauthorized
        let snapshot = cache.load()
        entries = snapshot?.entries ?? []
        syncedAt = snapshot?.syncedAt
        confirmed = Dictionary(entries.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
    }

    public func entries(in status: ListStatus) -> [LibraryEntry] {
        entries.filter { $0.list.shelf == status }.sorted { $0.list.updatedAt > $1.list.updatedAt }
    }

    /// Merges entries another process (the widget) wrote to the snapshot more recently than this store.
    /// Called on sign-out: in-flight work finishes without touching the cache or callbacks.
    public func deactivate() { active = false }

    public func reloadFromCache() {
        guard let snapshot = cache.load() else { return }
        for disk in snapshot.entries where (pending[disk.id] ?? 0) == 0 {
            guard let i = entries.firstIndex(where: { $0.id == disk.id }), disk.list.updatedAt > entries[i].list.updatedAt else { continue }
            entries[i] = disk
            confirmed[disk.id] = disk
        }
    }

    public func entry(id: Int) -> LibraryEntry? { entries.first { $0.id == id } }

    public var newEpisodeCount: Int { EpisodeSchedule.newEpisodeCount(entries, now: now()) }

    public func refresh() async {
        isRefreshing = true
        defer { isRefreshing = false }
        do {
            let fresh = try await service.fetchLibrary()
            guard active else { return }
            confirmed = Dictionary(fresh.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
            let local = Dictionary(entries.map { ($0.id, $0) }, uniquingKeysWith: { a, _ in a })
            var merged = fresh.map { item in (pending[item.id] ?? 0) > 0 ? (local[item.id] ?? item) : item }
            let freshIDs = Set(fresh.map(\.id))
            merged += entries.filter { !freshIDs.contains($0.id) && (pending[$0.id] ?? 0) > 0 }
            entries = merged
            syncedAt = now()
            persist()
        } catch MALError.unauthorized {
            onUnauthorized()
        } catch {
            errorMessage = Self.offlineMessage
        }
    }

    public func incrementEpisode(animeID: Int) async {
        guard let current = entry(id: animeID) else { return }
        let total = current.anime.numEpisodes
        guard total == 0 || current.list.watched < total else { return }
        let target = current.list.watched + 1
        if total > 0 && target == total { pendingCompletion = animeID }
        await mutate(animeID, local: { $0.watched = target }, ListChange(watched: target))
    }

    public func setWatched(animeID: Int, to value: Int) async {
        guard let current = entry(id: animeID) else { return }
        let total = current.anime.numEpisodes
        let target = max(0, total > 0 ? min(value, total) : value)
        guard target != current.list.watched else { return }
        if total > 0 && target == total { pendingCompletion = animeID }
        await mutate(animeID, local: { $0.watched = target }, ListChange(watched: target))
    }

    /// Sends counts the widget queued. Returns the ones that are done (sent, or the anime left the list).
    public func sendQueued(_ queued: [Int: Int]) async -> [Int: Int] {
        var done: [Int: Int] = [:]
        for (animeID, watched) in queued.sorted(by: { $0.key < $1.key }) {
            guard let current = entry(id: animeID) else {
                done[animeID] = watched
                continue
            }
            let total = current.anime.numEpisodes
            if total > 0 && watched == total { pendingCompletion = animeID }
            if await mutate(animeID, local: { $0.watched = watched }, ListChange(watched: watched)) {
                done[animeID] = watched
            }
        }
        return done
    }

    public func setStatus(animeID: Int, _ status: ListStatus) async {
        let endsRewatch = entry(id: animeID)?.list.isRewatching == true && status != .completed
        await mutate(animeID, local: {
            $0.status = status
            if endsRewatch { $0.isRewatching = false }
        }, ListChange(status: status, isRewatching: endsRewatch ? false : nil))
    }

    public func startRewatch(animeID: Int) async {
        guard let current = entry(id: animeID), current.list.status == .completed, !current.list.isRewatching else { return }
        await mutate(animeID, local: {
            $0.isRewatching = true
            $0.watched = 0
        }, ListChange(watched: 0, isRewatching: true))
    }

    public func stopRewatch(animeID: Int) async {
        guard let current = entry(id: animeID), current.list.isRewatching else { return }
        let total = current.anime.numEpisodes > 0 ? current.anime.numEpisodes : current.list.watched
        if pendingCompletion == animeID { pendingCompletion = nil }
        await mutate(animeID, local: {
            $0.isRewatching = false
            $0.watched = total
        }, ListChange(watched: total, isRewatching: false))
    }

    public func setScore(animeID: Int, _ score: Int) async {
        await mutate(animeID, local: { $0.score = score }, ListChange(score: score))
    }

    public func complete(animeID: Int, score: Int?) async {
        guard let current = entry(id: animeID) else { return }
        if pendingCompletion == animeID { pendingCompletion = nil }
        let total = current.anime.numEpisodes
        let watched = total > 0 ? total : nil
        let times = current.list.isRewatching ? current.list.timesRewatched + 1 : nil
        await mutate(animeID, local: {
            $0.status = .completed
            if let watched { $0.watched = watched }
            if let score { $0.score = score }
            if let times {
                $0.isRewatching = false
                $0.timesRewatched = times
            }
        }, ListChange(status: .completed, watched: watched, score: score,
                      isRewatching: times == nil ? nil : false, timesRewatched: times))
    }

    public func add(_ anime: Anime, status: ListStatus = .planToWatch) async {
        guard entry(id: anime.id) == nil else { return }
        entries.append(LibraryEntry(anime: anime, list: MyListStatus(status: status, score: 0, watched: 0, updatedAt: now())))
        await mutate(anime.id, local: { _ in }, ListChange(status: status))
    }

    public func remove(animeID: Int) async {
        guard let removed = entry(id: animeID) else { return }
        entries.removeAll { $0.id == animeID }
        await enqueue(animeID) { [self] in
            do {
                try await service.removeFromList(animeID: animeID)
                confirmed[animeID] = nil
                persist()
            } catch {
                if entry(id: animeID) == nil { entries.append(removed) }
                handle(error)
            }
        }
    }

    @discardableResult
    private func mutate(_ animeID: Int, local: (inout MyListStatus) -> Void, _ change: ListChange) async -> Bool {
        guard let i = entries.firstIndex(where: { $0.id == animeID }) else { return false }
        local(&entries[i].list)
        entries[i].list.updatedAt = now()
        pending[animeID, default: 0] += 1
        let queuedGeneration = generation[animeID, default: 0]
        var sent = false
        await enqueue(animeID) { [self] in
            defer { pending[animeID, default: 1] -= 1 }
            guard active, generation[animeID, default: 0] == queuedGeneration else { return }
            do {
                var server = try await service.updateListStatus(animeID: animeID, change)
                sent = true
                guard let j = entries.firstIndex(where: { $0.id == animeID }) else { return }
                if change.timesRewatched == nil {
                    server.timesRewatched = max(server.timesRewatched, entries[j].list.timesRewatched)
                }
                var updated = entries[j]
                updated.list = server
                confirmed[animeID] = updated
                if pending[animeID] == 1 { entries[j] = updated }
                persist()
            } catch {
                generation[animeID, default: 0] += 1
                revert(animeID)
                handle(error)
            }
        }
        return sent
    }

    private func enqueue(_ animeID: Int, _ work: @escaping @MainActor () async -> Void) async {
        let previous = chains[animeID]
        let task = Task { @MainActor in
            await previous?.value
            await work()
        }
        chains[animeID] = task
        await task.value
    }

    private func revert(_ animeID: Int) {
        if let good = confirmed[animeID] {
            if let j = entries.firstIndex(where: { $0.id == animeID }) { entries[j] = good }
        } else {
            entries.removeAll { $0.id == animeID }
        }
        if pendingCompletion == animeID { pendingCompletion = nil }
    }

    private func handle(_ error: Error) {
        guard active else { return }
        if case MALError.unauthorized = error {
            onUnauthorized()
        } else {
            errorMessage = Self.updateFailedMessage
        }
    }

    private func persist() {
        guard active else { return }
        reloadFromCache()
        try? cache.save(LibrarySnapshot(entries: entries, syncedAt: syncedAt ?? now()))
        onChange()
    }
}
