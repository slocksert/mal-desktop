import Foundation
import Testing
@testable import MALKit

@Test func crunchyrollSearchPrefersEnglishTitle() {
    let anime = Anime(id: 52991, title: "Sousou no Frieren", englishTitle: "Frieren: Beyond Journey's End", numEpisodes: 28)
    #expect(StreamingLinks.crunchyrollSearch(for: anime).absoluteString
        == "https://www.crunchyroll.com/search?q=Frieren:%20Beyond%20Journey's%20End")
}

@Test func crunchyrollSearchFallsBackToTitleWhenEnglishMissingOrEmpty() {
    let noEnglish = Anime(id: 1, title: "Kimi no Na wa.", numEpisodes: 1)
    let emptyEnglish = Anime(id: 1, title: "Kimi no Na wa.", englishTitle: "  ", numEpisodes: 1)
    #expect(StreamingLinks.crunchyrollSearch(for: noEnglish).absoluteString == "https://www.crunchyroll.com/search?q=Kimi%20no%20Na%20wa.")
    #expect(StreamingLinks.crunchyrollSearch(for: emptyEnglish) == StreamingLinks.crunchyrollSearch(for: noEnglish))
}

@Test func crunchyrollSearchEncodesReservedCharacters() {
    let anime = Anime(id: 2, title: "Fate/stay night & more?", numEpisodes: 1)
    let query = URLComponents(url: StreamingLinks.crunchyrollSearch(for: anime), resolvingAgainstBaseURL: false)?
        .queryItems?.first { $0.name == "q" }?.value
    #expect(query == "Fate/stay night & more?")
}

@Test func crunchyrollLinkExtractedFromMALStreamingSection() throws {
    let html = String(decoding: try fixture("mal_page_streaming", ext: "html"), as: UTF8.self)
    #expect(StreamingLinks.crunchyrollURL(fromMALPage: html)?.absoluteString == "https://www.crunchyroll.com/watch/GE00324920ARSA")
}

@Test func crunchyrollDirectHrefIsUsedAsIs() {
    let html = #"<a href="https://www.crunchyroll.com/series/GG5H5XQX4/frieren" target="_blank" title="Crunchyroll" class="broadcast-item">"#
    #expect(StreamingLinks.crunchyrollURL(fromMALPage: html)?.absoluteString == "https://www.crunchyroll.com/series/GG5H5XQX4/frieren")
}

@Test func crunchyrollLinkMissingOrForeignHostGivesNil() {
    let netflixOnly = #"<a href="https://click.justwatch.com/a?r=https%3A%2F%2Fwww.netflix.com%2Ftitle%2F1" target="_blank" title="Netflix">"#
    let spoofed = #"<a href="https://click.justwatch.com/a?r=https%3A%2F%2Fevil.example%2Fcrunchyroll.com" target="_blank" title="Crunchyroll">"#
    #expect(StreamingLinks.crunchyrollURL(fromMALPage: netflixOnly) == nil)
    #expect(StreamingLinks.crunchyrollURL(fromMALPage: spoofed) == nil)
}

@Test func resolverReturnsDirectLinkAndCachesIt() async throws {
    let http = MockHTTP()
    http.stub("GET", "/anime/52991", data: try fixture("mal_page_streaming", ext: "html"))
    let resolver = CrunchyrollResolver(http: http)
    let anime = Anime(id: 52991, title: "Sousou no Frieren", numEpisodes: 28)
    let first = await resolver.url(for: anime)
    let second = await resolver.url(for: anime)
    #expect(first.absoluteString == "https://www.crunchyroll.com/watch/GE00324920ARSA")
    #expect(second == first)
    #expect(http.requests.count == 1)
    #expect(http.requests.first?.url?.absoluteString == "https://myanimelist.net/anime/52991")
}

@Test func resolverFallsBackToSearchWhenPageFailsOrHasNoLink() async {
    let http = MockHTTP()
    http.stub("GET", "/anime/1", status: 404, data: Data())
    http.stub("GET", "/anime/2", data: Data("<html></html>".utf8))
    let resolver = CrunchyrollResolver(http: http)
    let failing = Anime(id: 1, title: "One", numEpisodes: 1)
    let noLink = Anime(id: 2, title: "Two", numEpisodes: 1)
    #expect(await resolver.url(for: failing) == StreamingLinks.crunchyrollSearch(for: failing))
    #expect(await resolver.url(for: noLink) == StreamingLinks.crunchyrollSearch(for: noLink))
}
