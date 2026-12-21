import Foundation
import Testing
@testable import MALKit

private let saturday2300 = Broadcast(dayOfTheWeek: "saturday", startTime: "23:00")

@Test func weekdayConvertsFromJST() throws {
    let e = entry(watched: 1, total: 12, airing: .currentlyAiring, broadcast: Broadcast(dayOfTheWeek: "sunday", startTime: "01:00"), startDate: "2026-10-04")
    let next = try #require(EpisodeSchedule.nextBroadcast(for: e.anime, after: date("2026-12-21 12:00")))
    #expect(Labels.weekday(next, calendar: calendar("America/Sao_Paulo"), locale: pt) == "sábado")
}

@Test func nextBroadcastIsNilWhenNotAiring() {
    let e = entry(watched: 1, total: 12, airing: .finishedAiring, broadcast: saturday2300)
    #expect(EpisodeSchedule.nextBroadcast(for: e.anime, after: date("2026-12-21 12:00")) == nil)
}

@Test func airedEpisodesCountsWeeklyBroadcasts() {
    let e = entry(watched: 0, total: 12, airing: .currentlyAiring, broadcast: saturday2300, startDate: "2026-10-03")
    #expect(EpisodeSchedule.airedEpisodes(for: e.anime, now: date("2026-10-24 23:30")) == 4)
    #expect(EpisodeSchedule.airedEpisodes(for: e.anime, now: date("2026-10-24 22:59")) == 3)
}

@Test func airedEpisodesCappedAtTotal() {
    let e = entry(watched: 0, total: 12, airing: .currentlyAiring, broadcast: saturday2300, startDate: "2026-10-03")
    #expect(EpisodeSchedule.airedEpisodes(for: e.anime, now: date("2027-10-03 00:00")) == 12)
}

@Test func airedEpisodesByStatus() {
    #expect(EpisodeSchedule.airedEpisodes(for: entry(watched: 0, total: 24).anime, now: .now) == 24)
    #expect(EpisodeSchedule.airedEpisodes(for: entry(watched: 0, total: 0).anime, now: .now) == nil)
    #expect(EpisodeSchedule.airedEpisodes(for: entry(watched: 0, total: 12, airing: .notYetAired).anime, now: .now) == 0)
    #expect(EpisodeSchedule.airedEpisodes(for: entry(watched: 0, total: 12, airing: .currentlyAiring).anime, now: .now) == nil)
}

@Test func newEpisodeCountOnlyWatchingAiringBehind() {
    let now = date("2026-10-24 23:30")
    let entries = [
        entry(id: 1, watched: 2, total: 12, airing: .currentlyAiring, broadcast: saturday2300, startDate: "2026-10-03"),
        entry(id: 2, watched: 4, total: 12, airing: .currentlyAiring, broadcast: saturday2300, startDate: "2026-10-03"),
        entry(id: 3, watched: 0, total: 12, status: .planToWatch, airing: .currentlyAiring, broadcast: saturday2300, startDate: "2026-10-03"),
        entry(id: 4, watched: 0, total: 12),
    ]
    #expect(EpisodeSchedule.hasNewEpisode(entries[0], now: now))
    #expect(!EpisodeSchedule.hasNewEpisode(entries[1], now: now))
    #expect(EpisodeSchedule.newEpisodeCount(entries, now: now) == 1)
}

@Test func newEpisodesComeFirstThenMostRecentlyUpdated() {
    let now = date("2026-10-24 23:30")
    let old = Date(timeIntervalSince1970: 100)
    let recent = Date(timeIntervalSince1970: 200)
    let entries = [
        entry(id: 1, watched: 4, total: 12, airing: .currentlyAiring, broadcast: saturday2300, startDate: "2026-10-03", updatedAt: recent),
        entry(id: 2, watched: 1, total: 12, airing: .currentlyAiring, broadcast: saturday2300, startDate: "2026-10-03", updatedAt: old),
        entry(id: 3, watched: 3, total: 24, updatedAt: old),
        entry(id: 4, watched: 2, total: 12, airing: .currentlyAiring, broadcast: saturday2300, startDate: "2026-10-03", updatedAt: recent),
    ]
    #expect(EpisodeSchedule.prioritizingNewEpisodes(entries, now: now).map(\.id) == [4, 2, 1, 3])
}
