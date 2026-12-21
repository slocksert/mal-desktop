import Foundation
@testable import MALKit

let jst = TimeZone(identifier: "Asia/Tokyo")!

func date(_ s: String, _ tz: TimeZone = jst) -> Date {
    let f = DateFormatter()
    f.locale = Locale(identifier: "en_US_POSIX")
    f.timeZone = tz
    f.dateFormat = "yyyy-MM-dd HH:mm"
    return f.date(from: s)!
}

func calendar(_ tzID: String) -> Calendar {
    var c = Calendar(identifier: .gregorian)
    c.timeZone = TimeZone(identifier: tzID)!
    return c
}

func entry(id: Int = 1, watched: Int, total: Int, status: ListStatus = .watching, airing: AiringStatus = .finishedAiring,
           broadcast: Broadcast? = nil, startDate: String? = nil, updatedAt: Date = Date(timeIntervalSince1970: 0)) -> LibraryEntry {
    LibraryEntry(
        anime: Anime(id: id, title: "Anime \(id)", numEpisodes: total, startDate: startDate, broadcast: broadcast, airingStatus: airing),
        list: MyListStatus(status: status, score: 0, watched: watched, updatedAt: updatedAt)
    )
}

let pt = Locale(identifier: "pt-BR")
let en = Locale(identifier: "en")
