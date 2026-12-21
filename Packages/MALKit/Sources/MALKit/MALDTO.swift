import Foundation

extension JSONDecoder {
    static let mal: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .convertFromSnakeCase
        d.dateDecodingStrategy = .iso8601
        return d
    }()
}

struct PictureDTO: Decodable {
    let medium: URL?
    let large: URL?
}

struct AlternativeTitlesDTO: Decodable {
    let en: String?
}

struct BroadcastDTO: Decodable {
    let dayOfTheWeek: String
    let startTime: String?
}

struct AnimeNodeDTO: Decodable {
    let id: Int
    let title: String
    let mainPicture: PictureDTO?
    let alternativeTitles: AlternativeTitlesDTO?
    let startDate: String?
    let mean: Double?
    let mediaType: String?
    let status: AiringStatus?
    let numEpisodes: Int?
    let startSeason: Season?
    let broadcast: BroadcastDTO?
    let myListStatus: ListStatusDTO?

    func model() -> Anime {
        Anime(
            id: id,
            title: title,
            englishTitle: alternativeTitles?.en.flatMap { $0.isEmpty ? nil : $0 },
            coverURL: mainPicture?.large ?? mainPicture?.medium,
            numEpisodes: numEpisodes ?? 0,
            mediaType: mediaType,
            startDate: startDate,
            season: startSeason,
            broadcast: broadcast.map { Broadcast(dayOfTheWeek: $0.dayOfTheWeek, startTime: $0.startTime) },
            airingStatus: status,
            mean: mean
        )
    }
}

struct ListStatusDTO: Decodable {
    let status: ListStatus
    let score: Int
    let numEpisodesWatched: Int
    let updatedAt: Date
    let isRewatching: Bool?
    let numTimesRewatched: Int?

    func model() -> MyListStatus {
        MyListStatus(status: status, score: score, watched: numEpisodesWatched, updatedAt: updatedAt,
                     isRewatching: isRewatching ?? false, timesRewatched: numTimesRewatched ?? 0)
    }
}

struct PagingDTO: Decodable {
    let next: URL?
}

struct AnimeListPageDTO: Decodable {
    struct Item: Decodable {
        let node: AnimeNodeDTO
        let listStatus: ListStatusDTO
    }

    let data: [Item]
    let paging: PagingDTO?

    var next: URL? { paging?.next }

    func entries() -> [LibraryEntry] {
        data.map { LibraryEntry(anime: $0.node.model(), list: $0.listStatus.model()) }
    }
}

struct SearchPageDTO: Decodable {
    struct Item: Decodable {
        let node: AnimeNodeDTO
    }

    let data: [Item]

    func results() -> [SearchResult] {
        data.map { SearchResult(anime: $0.node.model(), inList: $0.node.myListStatus?.status) }
    }
}
