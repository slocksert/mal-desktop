import Foundation
@testable import MALKit

actor MockLibraryService: LibraryService {
    struct Update: Equatable {
        let animeID: Int
        let status: ListStatus?
        let watched: Int?
        let score: Int?
    }

    var library: [LibraryEntry] = []
    var error: MALError?
    var delayNanos: UInt64 = 0
    private(set) var updates: [Update] = []
    private(set) var removed: [Int] = []
    private var inFlight = 0
    private(set) var maxInFlight = 0

    func set(error: MALError?) { self.error = error }
    func set(library: [LibraryEntry]) { self.library = library }
    func set(delayNanos: UInt64) { self.delayNanos = delayNanos }

    func fetchLibrary() async throws -> [LibraryEntry] {
        if let error { throw error }
        return library
    }

    func updateListStatus(animeID: Int, status: ListStatus?, watched: Int?, score: Int?) async throws -> MyListStatus {
        updates.append(Update(animeID: animeID, status: status, watched: watched, score: score))
        inFlight += 1
        maxInFlight = max(maxInFlight, inFlight)
        if delayNanos > 0 { try? await Task.sleep(nanoseconds: delayNanos) }
        inFlight -= 1
        if let error { throw error }
        return MyListStatus(status: status ?? .watching, score: score ?? 0, watched: watched ?? 0,
                            updatedAt: Date(timeIntervalSince1970: 1_900_000_000))
    }

    func removeFromList(animeID: Int) async throws {
        if let error { throw error }
        removed.append(animeID)
    }

    func search(_ query: String) async throws -> [SearchResult] { [] }
    func topRated() async throws -> [SearchResult] { [] }
}
