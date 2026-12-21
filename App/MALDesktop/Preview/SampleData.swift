import Foundation
import MALKit

enum SampleData {
    private static let friday = Broadcast(dayOfTheWeek: "friday", startTime: "23:00")

    private static func entry(_ id: Int, _ title: String, _ watched: Int, _ total: Int, status: ListStatus = .watching,
                              broadcast: Broadcast? = nil, start: String? = nil, english: String? = nil,
                              type: String = "tv", season: Season? = nil, score: Int = 0, hoursAgo: Double) -> LibraryEntry {
        LibraryEntry(
            anime: Anime(id: id, title: title, englishTitle: english, numEpisodes: total, mediaType: type, startDate: start,
                         season: season, broadcast: broadcast, airingStatus: broadcast == nil ? .finishedAiring : .currentlyAiring),
            list: MyListStatus(status: status, score: score, watched: watched, updatedAt: Date().addingTimeInterval(-hoursAgo * 3600))
        )
    }

    static let entries: [LibraryEntry] = [
        entry(52991, "Sousou no Frieren", 8, 28, broadcast: friday, start: "2026-10-02", english: "Frieren e a Jornada para o Além",
              season: Season(year: 2023, season: "fall"), score: 9, hoursAgo: 1),
        entry(57334, "Dandadan", 3, 12, broadcast: Broadcast(dayOfTheWeek: "thursday", startTime: "23:30"), start: "2026-10-01", hoursAgo: 2),
        entry(54492, "Kusuriya no Hitorigoto", 14, 24, hoursAgo: 3),
        entry(52588, "Kaijuu 8-gou", 10, 11, hoursAgo: 4),
        entry(58939, "Sakamoto Days", 5, 11, broadcast: Broadcast(dayOfTheWeek: "saturday", startTime: "23:00"), start: "2026-10-03", hoursAgo: 5),
        entry(49596, "Blue Lock", 2, 14, hoursAgo: 6),
        entry(57555, "Chainsaw Man – Arco da Reze", 0, 1, status: .planToWatch, type: "movie", hoursAgo: 7),
        entry(1, "Mononoke", 0, 12, status: .planToWatch, hoursAgo: 8),
        entry(37521, "Vinland Saga", 0, 24, status: .planToWatch, hoursAgo: 9),
        entry(5114, "Fullmetal Alchemist: Brotherhood", 64, 64, status: .completed, score: 10, hoursAgo: 100),
    ]

    static var snapshot: LibrarySnapshot { LibrarySnapshot(entries: entries, syncedAt: Date().addingTimeInterval(-120)) }
}

actor SampleService: LibraryService {
    private var library = SampleData.entries

    func fetchLibrary() async throws -> [LibraryEntry] { library }

    func updateListStatus(animeID: Int, _ change: ListChange) async throws -> MyListStatus {
        try await Task.sleep(for: .milliseconds(300))
        let current = library.first { $0.id == animeID }?.list ?? MyListStatus(status: .planToWatch, score: 0, watched: 0, updatedAt: .now)
        let next = MyListStatus(status: change.status ?? current.status, score: change.score ?? current.score,
                                watched: change.watched ?? current.watched, updatedAt: .now,
                                isRewatching: change.isRewatching ?? current.isRewatching,
                                timesRewatched: change.timesRewatched ?? current.timesRewatched)
        if let i = library.firstIndex(where: { $0.id == animeID }) { library[i].list = next }
        return next
    }

    func removeFromList(animeID: Int) async throws { library.removeAll { $0.id == animeID } }

    func topRated() async throws -> [SearchResult] {
        [
            SearchResult(anime: Anime(id: 52991, title: "Sousou no Frieren", englishTitle: "Frieren: Beyond Journey's End", numEpisodes: 28,
                                      mediaType: "tv", season: Season(year: 2023, season: "fall"), mean: 9.3), inList: nil),
            SearchResult(anime: Anime(id: 5114, title: "Fullmetal Alchemist: Brotherhood", numEpisodes: 64, mediaType: "tv",
                                      season: Season(year: 2009, season: "spring"), mean: 9.1), inList: nil),
        ]
    }

    func search(_ query: String) async throws -> [SearchResult] {
        [
            SearchResult(anime: Anime(id: 44511, title: "Chainsaw Man", numEpisodes: 12, mediaType: "tv",
                                      season: Season(year: 2022, season: "fall"), mean: 8.5), inList: nil),
            SearchResult(anime: Anime(id: 57555, title: "Chainsaw Man – O Filme: Arco da Reze", numEpisodes: 1, mediaType: "movie",
                                      season: Season(year: 2025, season: "summer"), mean: 8.7), inList: .planToWatch),
        ]
    }
}
