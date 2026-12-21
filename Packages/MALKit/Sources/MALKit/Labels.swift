import Foundation

public enum EpisodeHint: Equatable, Sendable {
    case lastEpisode
    case newEpisode(weekday: String)
}

public enum Labels {
    public static func progress(_ entry: LibraryEntry) -> String {
        let total = entry.anime.numEpisodes > 0 ? String(entry.anime.numEpisodes) : "?"
        return "ep \(entry.list.watched) / \(total)"
    }

    public static func hint(_ entry: LibraryEntry, now: Date, calendar: Calendar = .current, locale: Locale = .current) -> EpisodeHint? {
        let total = entry.anime.numEpisodes
        if total > 0 && entry.list.watched == total - 1 { return .lastEpisode }
        guard let next = EpisodeSchedule.nextBroadcast(for: entry.anime, after: now) else { return nil }
        return .newEpisode(weekday: weekday(next, calendar: calendar, locale: locale))
    }

    public static func hintText(_ hint: EpisodeHint, locale: Locale = .current) -> String {
        switch hint {
        case .lastEpisode: L10n.string("last ep!", locale: locale)
        case .newEpisode(let weekday): L10n.string("new ep on \(weekday)", locale: locale)
        }
    }

    public static func weekday(_ date: Date, calendar: Calendar = .current, locale: Locale = .current) -> String {
        switch calendar.component(.weekday, from: date) {
        case 1: L10n.string("Sunday", locale: locale)
        case 2: L10n.string("Monday", locale: locale)
        case 3: L10n.string("Tuesday", locale: locale)
        case 4: L10n.string("Wednesday", locale: locale)
        case 5: L10n.string("Thursday", locale: locale)
        case 6: L10n.string("Friday", locale: locale)
        default: L10n.string("Saturday", locale: locale)
        }
    }

    public static func score(_ score: Int, locale: Locale = .current) -> String {
        guard let word = scoreWord(score, locale: locale) else { return L10n.string("No score", locale: locale) }
        return "\(score) · \(word)"
    }

    private static func scoreWord(_ score: Int, locale: Locale) -> String? {
        switch score {
        case 1: L10n.string("Appalling", locale: locale)
        case 2: L10n.string("Horrible", locale: locale)
        case 3: L10n.string("Very Bad", locale: locale)
        case 4: L10n.string("Bad", locale: locale)
        case 5: L10n.string("Average", locale: locale)
        case 6: L10n.string("Fine", locale: locale)
        case 7: L10n.string("Good", locale: locale)
        case 8: L10n.string("Very Good", locale: locale)
        case 9: L10n.string("Great", locale: locale)
        case 10: L10n.string("Masterpiece", locale: locale)
        default: nil
        }
    }

    public static func status(_ status: ListStatus, locale: Locale = .current) -> String {
        switch status {
        case .watching: L10n.string("Watching", locale: locale)
        case .completed: L10n.string("Completed", locale: locale)
        case .onHold: L10n.string("On Hold", locale: locale)
        case .dropped: L10n.string("Dropped", locale: locale)
        case .planToWatch: L10n.string("Plan to Watch", locale: locale)
        }
    }

    public static func updatedAgo(_ date: Date, now: Date, locale: Locale = .current) -> String {
        let seconds = now.timeIntervalSince(date)
        if seconds < 60 { return L10n.string("Updated just now", locale: locale) }
        if seconds < 3600 { return L10n.string("Updated \(Int(seconds / 60)) min ago", locale: locale) }
        return L10n.string("Updated \(Int(seconds / 3600)) h ago", locale: locale)
    }

    public static func rewatching(locale: Locale = .current) -> String {
        L10n.string("Rewatching", locale: locale)
    }

    public static func timesRewatched(_ times: Int, locale: Locale = .current) -> String {
        L10n.string("Rewatched \(times)×", locale: locale)
    }

    public static func shortStatus(_ status: ListStatus, locale: Locale = .current) -> String {
        status == .planToWatch ? L10n.string("Planned", locale: locale) : Self.status(status, locale: locale)
    }

    public static func mediaType(_ type: String?, locale: Locale = .current) -> String? {
        guard let type else { return nil }
        switch type {
        case "tv": return "TV"
        case "movie": return L10n.string("Movie", locale: locale)
        case "ona": return "ONA"
        case "ova": return "OVA"
        case "special", "tv_special": return L10n.string("Special", locale: locale)
        case "music": return L10n.string("Music", locale: locale)
        default: return type.uppercased()
        }
    }

    public static func season(_ season: Season, locale: Locale = .current) -> String {
        let name = switch season.season {
        case "winter": L10n.string("Winter", locale: locale)
        case "spring": L10n.string("Spring", locale: locale)
        case "summer": L10n.string("Summer", locale: locale)
        case "fall": L10n.string("Fall", locale: locale)
        default: season.season
        }
        return "\(name) \(season.year)"
    }

    private static func episodes(_ anime: Anime) -> String {
        anime.numEpisodes > 0 ? "\(anime.numEpisodes) eps" : "? eps"
    }

    public static func detailMeta(_ anime: Anime, locale: Locale = .current) -> String {
        [mediaType(anime.mediaType, locale: locale), anime.season.map { season($0, locale: locale) }, episodes(anime)].compactMap { $0 }.joined(separator: " · ")
    }

    public static func searchMeta(_ anime: Anime, locale: Locale = .current) -> String {
        let eps = anime.mediaType == "movie" ? nil : episodes(anime)
        return [mediaType(anime.mediaType, locale: locale), anime.season.map { String($0.year) }, eps].compactMap { $0 }.joined(separator: " · ")
    }

    public static func mean(_ mean: Double?) -> String {
        guard let mean else { return "★ —" }
        return "★ " + String(format: "%.1f", mean)
    }
}
