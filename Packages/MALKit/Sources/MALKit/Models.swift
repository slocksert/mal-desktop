import Foundation

public enum ListStatus: String, Codable, CaseIterable, Sendable {
    case watching
    case completed
    case onHold = "on_hold"
    case dropped
    case planToWatch = "plan_to_watch"
}

public enum AiringStatus: String, Codable, Sendable {
    case finishedAiring = "finished_airing"
    case currentlyAiring = "currently_airing"
    case notYetAired = "not_yet_aired"
}

public struct Broadcast: Codable, Hashable, Sendable {
    public var dayOfTheWeek: String
    public var startTime: String?

    public init(dayOfTheWeek: String, startTime: String?) {
        self.dayOfTheWeek = dayOfTheWeek
        self.startTime = startTime
    }
}

public struct Season: Codable, Hashable, Sendable {
    public var year: Int
    public var season: String

    public init(year: Int, season: String) {
        self.year = year
        self.season = season
    }
}

public struct Anime: Codable, Hashable, Identifiable, Sendable {
    public var id: Int
    public var title: String
    public var englishTitle: String?
    public var coverURL: URL?
    /// 0 means unknown.
    public var numEpisodes: Int
    public var mediaType: String?
    public var startDate: String?
    public var season: Season?
    public var broadcast: Broadcast?
    public var airingStatus: AiringStatus?
    public var mean: Double?

    public init(id: Int, title: String, englishTitle: String? = nil, coverURL: URL? = nil, numEpisodes: Int,
                mediaType: String? = nil, startDate: String? = nil, season: Season? = nil,
                broadcast: Broadcast? = nil, airingStatus: AiringStatus? = nil, mean: Double? = nil) {
        self.id = id
        self.title = title
        self.englishTitle = englishTitle
        self.coverURL = coverURL
        self.numEpisodes = numEpisodes
        self.mediaType = mediaType
        self.startDate = startDate
        self.season = season
        self.broadcast = broadcast
        self.airingStatus = airingStatus
        self.mean = mean
    }
}

public struct MyListStatus: Codable, Hashable, Sendable {
    public var status: ListStatus
    public var score: Int
    public var watched: Int
    public var updatedAt: Date

    public init(status: ListStatus, score: Int, watched: Int, updatedAt: Date) {
        self.status = status
        self.score = score
        self.watched = watched
        self.updatedAt = updatedAt
    }
}

public struct LibraryEntry: Codable, Hashable, Identifiable, Sendable {
    public var anime: Anime
    public var list: MyListStatus
    public var id: Int { anime.id }

    public init(anime: Anime, list: MyListStatus) {
        self.anime = anime
        self.list = list
    }
}

public struct SearchResult: Hashable, Identifiable, Sendable {
    public var anime: Anime
    public var inList: ListStatus?
    public var id: Int { anime.id }

    public init(anime: Anime, inList: ListStatus?) {
        self.anime = anime
        self.inList = inList
    }
}
