import Foundation
import Testing
@testable import MALKit

private let t = Date(timeIntervalSince1970: 1_800_000_000)

@Test func progressKnownTotal() { #expect(Labels.progress(entry(watched: 8, total: 28)) == "ep 8 / 28") }

@Test func progressUnknownTotal() { #expect(Labels.progress(entry(watched: 8, total: 0)) == "ep 8 / ?") }

@Test func lastEpisodeHint() {
    #expect(Labels.hint(entry(watched: 10, total: 11), now: t) == .lastEpisode)
    #expect(Labels.hintText(.lastEpisode, locale: pt) == "último ep!")
    #expect(Labels.hintText(.lastEpisode, locale: en) == "last ep!")
}

@Test func noHintForFinishedShowMidway() { #expect(Labels.hint(entry(watched: 3, total: 12), now: t) == nil) }

@Test func newEpisodeHintUsesLocalWeekday() {
    let e = entry(watched: 3, total: 28, airing: .currentlyAiring, broadcast: Broadcast(dayOfTheWeek: "friday", startTime: "23:00"), startDate: "2026-10-02")
    let hint = Labels.hint(e, now: date("2026-12-21 12:00"), calendar: calendar("America/Sao_Paulo"), locale: pt)
    #expect(hint == .newEpisode(weekday: "sexta"))
    #expect(Labels.hintText(hint!, locale: pt) == "novo ep sexta")
    let enHint = Labels.hint(e, now: date("2026-12-21 12:00"), calendar: calendar("America/Sao_Paulo"), locale: en)
    #expect(enHint == .newEpisode(weekday: "Friday"))
    #expect(Labels.hintText(enHint!, locale: en) == "new ep on Friday")
}

@Test func scoreLabels() {
    #expect(Labels.score(9, locale: pt) == "9 · Ótimo")
    #expect(Labels.score(10, locale: pt) == "10 · Obra-prima")
    #expect(Labels.score(1, locale: pt) == "1 · Péssimo")
    #expect(Labels.score(0, locale: pt) == "Sem nota")
    #expect((0...10).map { Labels.score($0, locale: en) } == ["No score", "1 · Appalling", "2 · Horrible", "3 · Very Bad", "4 · Bad",
        "5 · Average", "6 · Fine", "7 · Good", "8 · Very Good", "9 · Great", "10 · Masterpiece"])
}

@Test func statusTitles() {
    #expect(ListStatus.allCases.map { Labels.status($0, locale: pt) } == ["Assistindo", "Completo", "Pausado", "Dropado", "Planejo assistir"])
    #expect(ListStatus.allCases.map { Labels.status($0, locale: en) } == ["Watching", "Completed", "On Hold", "Dropped", "Plan to Watch"])
}

@Test func updatedAgoFormats() {
    #expect(Labels.updatedAgo(t, now: t + 30, locale: pt) == "Atualizado agora")
    #expect(Labels.updatedAgo(t, now: t + 120, locale: pt) == "Atualizado há 2 min")
    #expect(Labels.updatedAgo(t, now: t + 7200, locale: pt) == "Atualizado há 2 h")
    #expect(Labels.updatedAgo(t, now: t + 30, locale: en) == "Updated just now")
    #expect(Labels.updatedAgo(t, now: t + 120, locale: en) == "Updated 2 min ago")
    #expect(Labels.updatedAgo(t, now: t + 7200, locale: en) == "Updated 2 h ago")
}

@Test func unsupportedLanguageFallsBackToEnglish() {
    #expect(Labels.status(.watching, locale: Locale(identifier: "fr-FR")) == "Watching")
}

@Test func everyScoreAndWeekdayIsTranslatedToPortuguese() {
    #expect((1...10).map { Labels.score($0, locale: pt) } == ["1 · Péssimo", "2 · Horrível", "3 · Muito ruim", "4 · Ruim", "5 · Mediano",
        "6 · Razoável", "7 · Bom", "8 · Muito bom", "9 · Ótimo", "10 · Obra-prima"])
    let sunday = date("2026-12-20 12:00")
    let week = (0..<7).map { Labels.weekday(sunday.addingTimeInterval(Double($0) * 86_400), calendar: calendar("Asia/Tokyo"), locale: pt) }
    #expect(week == ["domingo", "segunda", "terça", "quarta", "quinta", "sexta", "sábado"])
}
