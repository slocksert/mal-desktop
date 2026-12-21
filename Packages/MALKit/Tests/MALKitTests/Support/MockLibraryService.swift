import Foundation
@testable import MALKit

actor MockLibraryService: LibraryService {
    struct Update: Equatable {
        let animeID: Int
        let status: ListStatus?
        let watched: Int?
        let score: Int?
        var isRewatching: Bool? = nil
        var timesRewatched: Int? = nil
    }

    var library: [LibraryEntry] = []
    var error: MALError?
    var delayNanos: UInt64 = 0
    private(set) var updates: [Update] = []
    private(set) var removed: [Int] = []
    private var server: [Int: MyListStatus] = [:]
    private var inFlight = 0
    private(set) var maxInFlight = 0

    func set(error: MALError?) { self.error = error }
    func set(library: [LibraryEntry]) { self.library = library }
    func set(delayNanos: UInt64) { self.delayNanos = delayNanos }
    func seed(_ entries: [LibraryEntry]) { for e in entries { server[e.id] = e.list } }

    func fetchLibrary() async throws -> [LibraryEntry] {
        if let error { throw error }
        return library
    }

    func updateListStatus(animeID: Int, _ change: ListChange) async throws -> MyListStatus {
        updates.append(Update(animeID: animeID, status: change.status, watched: change.watched, score: change.score,
                              isRewatching: change.isRewatching, timesRewatched: change.timesRewatched))
        inFlight += 1
        maxInFlight = max(maxInFlight, inFlight)
        if delayNanos > 0 { try? await Task.sleep(nanoseconds: delayNanos) }
        inFlight -= 1
        if let error { throw error }
        var state = server[animeID] ?? MyListStatus(status: .watching, score: 0, watched: 0, updatedAt: .distantPast)
        if let status = change.status { state.status = status }
        if let watched = change.watched { state.watched = watched }
        if let score = change.score { state.score = score }
        if let rewatching = change.isRewatching { state.isRewatching = rewatching }
        if let times = change.timesRewatched { state.timesRewatched = times }
        state.updatedAt = Date(timeIntervalSince1970: 1_900_000_000)
        server[animeID] = state
        return state
    }

    func removeFromList(animeID: Int) async throws {
        if let error { throw error }
        removed.append(animeID)
    }

    func search(_ query: String) async throws -> [SearchResult] { [] }
    func topRated() async throws -> [SearchResult] { [] }
}
