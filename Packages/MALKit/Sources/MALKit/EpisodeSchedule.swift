import Foundation

/// MAL has no aired-episode field, so aired counts are estimated from the weekly JST broadcast slot.
public enum EpisodeSchedule {
    static let tokyo: Calendar = {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = TimeZone(identifier: "Asia/Tokyo")!
        return c
    }()

    private static let weekdays = ["sunday", "monday", "tuesday", "wednesday", "thursday", "friday", "saturday"]
    private static let week: TimeInterval = 7 * 24 * 3600

    private static func slot(_ broadcast: Broadcast) -> DateComponents? {
        guard let index = weekdays.firstIndex(of: broadcast.dayOfTheWeek.lowercased()) else { return nil }
        let parts = (broadcast.startTime ?? "00:00").split(separator: ":").compactMap { Int($0) }
        return DateComponents(hour: parts.first ?? 0, minute: parts.count > 1 ? parts[1] : 0, weekday: index + 1)
    }

    private static func firstBroadcast(_ anime: Anime) -> Date? {
        guard let broadcast = anime.broadcast, let slot = slot(broadcast), let start = anime.startDate else { return nil }
        let parts = start.split(separator: "-").compactMap { Int($0) }
        guard parts.count == 3,
              let day = tokyo.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])) else { return nil }
        return tokyo.nextDate(after: day.addingTimeInterval(-1), matching: slot, matchingPolicy: .nextTime)
    }

    public static func nextBroadcast(for anime: Anime, after now: Date) -> Date? {
        guard anime.airingStatus == .currentlyAiring, let broadcast = anime.broadcast, let slot = slot(broadcast) else { return nil }
        return tokyo.nextDate(after: now, matching: slot, matchingPolicy: .nextTime)
    }

    public static func airedEpisodes(for anime: Anime, now: Date) -> Int? {
        switch anime.airingStatus {
        case .notYetAired:
            return 0
        case .currentlyAiring:
            guard let first = firstBroadcast(anime) else { return nil }
            guard now >= first else { return 0 }
            let count = Int(now.timeIntervalSince(first) / week) + 1
            return anime.numEpisodes > 0 ? min(count, anime.numEpisodes) : count
        case .finishedAiring, nil:
            return anime.numEpisodes > 0 ? anime.numEpisodes : nil
        }
    }

    public static func hasNewEpisode(_ entry: LibraryEntry, now: Date) -> Bool {
        guard entry.list.status == .watching, entry.anime.airingStatus == .currentlyAiring,
              let aired = airedEpisodes(for: entry.anime, now: now) else { return false }
        return aired > entry.list.watched
    }

    public static func prioritizingNewEpisodes(_ entries: [LibraryEntry], now: Date) -> [LibraryEntry] {
        entries
            .map { (entry: $0, isNew: hasNewEpisode($0, now: now)) }
            .sorted { $0.isNew != $1.isNew ? $0.isNew : $0.entry.list.updatedAt > $1.entry.list.updatedAt }
            .map(\.entry)
    }

    public static func newEpisodeCount(_ entries: [LibraryEntry], now: Date) -> Int {
        entries.filter { hasNewEpisode($0, now: now) }.count
    }
}
