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
    /// MAL keeps a rewatch as `completed` with this flag set.
    public var isRewatching: Bool
    public var timesRewatched: Int

    public init(status: ListStatus, score: Int, watched: Int, updatedAt: Date, isRewatching: Bool = false, timesRewatched: Int = 0) {
        self.status = status
        self.score = score
        self.watched = watched
        self.updatedAt = updatedAt
        self.isRewatching = isRewatching
        self.timesRewatched = timesRewatched
    }

    /// The list the entry is shown in: a rewatch sits with what you're watching.
    public var shelf: ListStatus { isRewatching ? .watching : status }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        status = try c.decode(ListStatus.self, forKey: .status)
        score = try c.decode(Int.self, forKey: .score)
        watched = try c.decode(Int.self, forKey: .watched)
        updatedAt = try c.decode(Date.self, forKey: .updatedAt)
        isRewatching = try c.decodeIfPresent(Bool.self, forKey: .isRewatching) ?? false
        timesRewatched = try c.decodeIfPresent(Int.self, forKey: .timesRewatched) ?? 0
    }
}

public struct ListChange: Equatable, Sendable {
    public var status: ListStatus?
    public var watched: Int?
    public var score: Int?
    public var isRewatching: Bool?
    public var timesRewatched: Int?

    public init(status: ListStatus? = nil, watched: Int? = nil, score: Int? = nil, isRewatching: Bool? = nil, timesRewatched: Int? = nil) {
        self.status = status
        self.watched = watched
        self.score = score
        self.isRewatching = isRewatching
        self.timesRewatched = timesRewatched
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
