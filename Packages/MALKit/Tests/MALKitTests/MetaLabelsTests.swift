import Foundation
import Testing
@testable import MALKit

private let kinds: [String?] = ["tv", "movie", "ona", "ova", "special", "tv_special", "music", nil]

@Test func mediaTypeNames() {
    #expect(kinds.map { Labels.mediaType($0, locale: pt) } == ["TV", "Filme", "ONA", "OVA", "Especial", "Especial", "Música", nil])
    #expect(kinds.map { Labels.mediaType($0, locale: en) } == ["TV", "Movie", "ONA", "OVA", "Special", "Special", "Music", nil])
}

@Test func seasonNames() {
    #expect(Labels.season(Season(year: 2023, season: "fall"), locale: pt) == "Outono 2023")
    #expect(Labels.season(Season(year: 2024, season: "winter"), locale: pt) == "Inverno 2024")
    #expect(Labels.season(Season(year: 2024, season: "spring"), locale: pt) == "Primavera 2024")
    #expect(Labels.season(Season(year: 2024, season: "summer"), locale: pt) == "Verão 2024")
    #expect(Labels.season(Season(year: 2023, season: "fall"), locale: en) == "Fall 2023")
    #expect(Labels.season(Season(year: 2024, season: "winter"), locale: en) == "Winter 2024")
}

@Test func detailMeta() {
    let a = Anime(id: 1, title: "Frieren", numEpisodes: 28, mediaType: "tv", season: Season(year: 2023, season: "fall"))
    #expect(Labels.detailMeta(a, locale: pt) == "TV · Outono 2023 · 28 eps")
    #expect(Labels.detailMeta(a, locale: en) == "TV · Fall 2023 · 28 eps")
    #expect(Labels.detailMeta(Anime(id: 2, title: "X", numEpisodes: 0, mediaType: "tv"), locale: pt) == "TV · ? eps")
}

@Test func searchMeta() {
    #expect(Labels.searchMeta(Anime(id: 1, title: "CSM", numEpisodes: 12, mediaType: "tv", season: Season(year: 2022, season: "fall")), locale: pt) == "TV · 2022 · 12 eps")
    #expect(Labels.searchMeta(Anime(id: 2, title: "Reze", numEpisodes: 1, mediaType: "movie", season: Season(year: 2025, season: "summer")), locale: pt) == "Filme · 2025")
    #expect(Labels.searchMeta(Anime(id: 2, title: "Reze", numEpisodes: 1, mediaType: "movie", season: Season(year: 2025, season: "summer")), locale: en) == "Movie · 2025")
    #expect(Labels.searchMeta(Anime(id: 3, title: "S2", numEpisodes: 0, mediaType: "tv", season: Season(year: 2026, season: "fall")), locale: pt) == "TV · 2026 · ? eps")
}

@Test func shortStatusNames() {
    #expect(ListStatus.allCases.map { Labels.shortStatus($0, locale: pt) } == ["Assistindo", "Completo", "Pausado", "Dropado", "Planejo"])
    #expect(ListStatus.allCases.map { Labels.shortStatus($0, locale: en) } == ["Watching", "Completed", "On Hold", "Dropped", "Planned"])
}

@Test func meanText() {
    #expect(Labels.mean(8.53) == "★ 8.5")
    #expect(Labels.mean(nil) == "★ —")
}
