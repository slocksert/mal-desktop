import Foundation
import Testing
@testable import MALKit

@Test func decodesListPage() throws {
    let page = try JSONDecoder.mal.decode(AnimeListPageDTO.self, from: fixture("animelist_page1"))
    let e = page.entries()
    #expect(e.count == 2)
    #expect(e[0].anime.id == 52991 && e[0].anime.numEpisodes == 28)
    #expect(e[0].anime.englishTitle == "Frieren: Beyond Journey's End")
    #expect(e[0].anime.broadcast == Broadcast(dayOfTheWeek: "friday", startTime: "23:00"))
    #expect(e[0].anime.airingStatus == .currentlyAiring)
    #expect(e[0].anime.season == Season(year: 2023, season: "fall"))
    #expect(e[0].anime.coverURL == URL(string: "https://cdn.myanimelist.net/images/anime/1015/138006l.jpg"))
    #expect(e[0].list == MyListStatus(status: .watching, score: 9, watched: 8, updatedAt: ISO8601DateFormatter().date(from: "2026-12-20T10:00:00Z")!))
    #expect(page.next != nil)
}

@Test func lastPageHasNoNext() throws {
    let page = try JSONDecoder.mal.decode(AnimeListPageDTO.self, from: fixture("animelist_page2"))
    #expect(page.next == nil)
    #expect(page.entries().first?.anime.coverURL == nil)
}

@Test func decodesSearchInList() throws {
    let r = try JSONDecoder.mal.decode(SearchPageDTO.self, from: fixture("search")).results()
    #expect(r.map(\.inList) == [nil, .planToWatch])
    #expect(r[0].anime.coverURL == URL(string: "https://cdn.myanimelist.net/images/anime/1806/126216.jpg"))
}

@Test func libraryEntryRoundTripsForCache() throws {
    let e = try JSONDecoder.mal.decode(AnimeListPageDTO.self, from: fixture("animelist_page1")).entries()
    let data = try JSONEncoder().encode(e)
    #expect(try JSONDecoder().decode([LibraryEntry].self, from: data) == e)
}
