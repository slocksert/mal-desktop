import Foundation
import MALKit
import WidgetKit

enum WidgetEnvironment {
    static var groupID: String { Bundle.main.object(forInfoDictionaryKey: "AppGroupID") as? String ?? "" }
    static var clientID: String { Bundle.main.object(forInfoDictionaryKey: "MALClientID") as? String ?? "" }
    static var directory: URL { CacheStore.appGroupDirectory(groupID: groupID) }
    static var cache: CacheStore { CacheStore(directory: directory) }
    static var imageCache: ImageCache { ImageCache(directory: directory, http: URLSession.shared) }
    static var tokens: TokenStore { KeychainTokenStore(accessGroup: groupID) }

    static func api() -> MALAPI {
        let oauth = OAuthClient(config: OAuthConfig(clientID: clientID), http: URLSession.shared)
        return MALAPI(oauth: oauth, tokens: tokens, http: URLSession.shared)
    }
}

struct LibraryWidgetEntry: TimelineEntry {
    let date: Date
    let watching: [LibraryEntry]
    let planned: [LibraryEntry]
    let newCount: Int
    let loggedIn: Bool

    static func make(snapshot: LibrarySnapshot?, loggedIn: Bool, date: Date) -> LibraryWidgetEntry {
        let entries = snapshot?.entries ?? []
        func sorted(_ status: ListStatus) -> [LibraryEntry] {
            entries.filter { $0.list.status == status }.sorted { $0.list.updatedAt > $1.list.updatedAt }
        }
        let watching = EpisodeSchedule.prioritizingNewEpisodes(entries.filter { $0.list.status == .watching }, now: date)
        return LibraryWidgetEntry(date: date, watching: watching, planned: sorted(.planToWatch),
                                  newCount: EpisodeSchedule.newEpisodeCount(entries, now: date), loggedIn: loggedIn)
    }

    static var placeholder: LibraryWidgetEntry {
        let anime = Anime(id: 0, title: "Sousou no Frieren", numEpisodes: 28)
        let item = LibraryEntry(anime: anime, list: MyListStatus(status: .watching, score: 0, watched: 8, updatedAt: .now))
        return LibraryWidgetEntry(date: .now, watching: Array(repeating: item, count: 4), planned: [], newCount: 0, loggedIn: true)
    }
}

struct Provider: TimelineProvider {
    func placeholder(in context: Context) -> LibraryWidgetEntry { .placeholder }

    func getSnapshot(in context: Context, completion: @escaping (LibraryWidgetEntry) -> Void) {
        completion(current(at: .now))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<LibraryWidgetEntry>) -> Void) {
        let now = Date()
        let first = current(at: now)
        var entries = [first]
        let next = first.watching.compactMap { EpisodeSchedule.nextBroadcast(for: $0.anime, after: now) }.min()
        if let next, next < now.addingTimeInterval(30 * 60) {
            entries.append(current(at: next.addingTimeInterval(60)))
        }
        completion(Timeline(entries: entries, policy: .after(now.addingTimeInterval(30 * 60))))
    }

    private func current(at date: Date) -> LibraryWidgetEntry {
        let loggedIn = (try? WidgetEnvironment.tokens.load()) != nil
        return .make(snapshot: loggedIn ? WidgetEnvironment.cache.load() : nil, loggedIn: loggedIn, date: date)
    }
}
