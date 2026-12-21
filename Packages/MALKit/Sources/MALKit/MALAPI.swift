import Foundation

public protocol LibraryService: Sendable {
    func fetchLibrary() async throws -> [LibraryEntry]
    func updateListStatus(animeID: Int, _ change: ListChange) async throws -> MyListStatus
    func removeFromList(animeID: Int) async throws
    func search(_ query: String) async throws -> [SearchResult]
    func topRated() async throws -> [SearchResult]
}

extension LibraryService {
    public func updateListStatus(animeID: Int, status: ListStatus?, watched: Int?, score: Int?) async throws -> MyListStatus {
        try await updateListStatus(animeID: animeID, ListChange(status: status, watched: watched, score: score))
    }
}

public actor MALAPI: LibraryService {
    static let base = URL(string: "https://api.myanimelist.net/v2")!
    static let listFields = "list_status{num_times_rewatched},num_episodes,main_picture,broadcast,status,start_date,start_season,media_type,alternative_titles,mean"
    static let browseFields = "num_episodes,main_picture,mean,media_type,start_season,start_date,broadcast,status,alternative_titles,my_list_status{num_times_rewatched}"

    private let oauth: OAuthClient
    private let tokens: TokenStore
    private let http: HTTPClient
    private let now: @Sendable () -> Date
    private let sleep: @Sendable (Duration) async throws -> Void
    private var refreshing: Task<OAuthToken, Error>?

    public init(oauth: OAuthClient, tokens: TokenStore, http: HTTPClient, now: @escaping @Sendable () -> Date = { Date() },
                sleep: @escaping @Sendable (Duration) async throws -> Void = { try await Task.sleep(for: $0) }) {
        self.oauth = oauth
        self.tokens = tokens
        self.http = http
        self.now = now
        self.sleep = sleep
    }

    public func fetchLibrary() async throws -> [LibraryEntry] {
        var url: URL? = Self.url("users/@me/animelist", [
            ("fields", Self.listFields), ("limit", "1000"), ("nsfw", "true"),
        ])
        var all: [LibraryEntry] = []
        while let next = url {
            let page: AnimeListPageDTO = try decode(try await send(URLRequest(url: next)))
            all += page.entries()
            url = page.next
        }
        return all
    }

    public func updateListStatus(animeID: Int, _ change: ListChange) async throws -> MyListStatus {
        var fields: [(String, String)] = []
        if let status = change.status { fields.append(("status", status.rawValue)) }
        if let watched = change.watched { fields.append(("num_watched_episodes", String(watched))) }
        if let score = change.score { fields.append(("score", String(score))) }
        if let rewatching = change.isRewatching { fields.append(("is_rewatching", rewatching ? "true" : "false")) }
        if let times = change.timesRewatched { fields.append(("num_times_rewatched", String(times))) }
        var req = URLRequest(url: Self.url("anime/\(animeID)/my_list_status"))
        req.httpMethod = "PATCH"
        req.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        req.httpBody = Form.encode(fields)
        let dto: ListStatusDTO = try decode(try await send(req))
        return dto.model()
    }

    public func removeFromList(animeID: Int) async throws {
        var req = URLRequest(url: Self.url("anime/\(animeID)/my_list_status"))
        req.httpMethod = "DELETE"
        _ = try await send(req, accepting: [404])
    }

    public func search(_ query: String) async throws -> [SearchResult] {
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard q.count >= 3 else { return [] }
        let req = URLRequest(url: Self.url("anime", [("q", q), ("limit", "10"), ("fields", Self.browseFields)]))
        let page: SearchPageDTO = try decode(try await send(req))
        return page.results()
    }

    public func topRated() async throws -> [SearchResult] {
        let req = URLRequest(url: Self.url("anime/ranking", [("ranking_type", "all"), ("limit", "30"), ("fields", Self.browseFields)]))
        let page: SearchPageDTO = try decode(try await send(req))
        return page.results()
    }

    private static func url(_ path: String, _ query: [(String, String)] = []) -> URL {
        var c = URLComponents(url: base.appendingPathComponent(path), resolvingAgainstBaseURL: false)!
        if !query.isEmpty { c.queryItems = query.map { URLQueryItem(name: $0.0, value: $0.1) } }
        return c.url!
    }

    private func decode<T: Decodable>(_ data: Data) throws -> T {
        do { return try JSONDecoder.mal.decode(T.self, from: data) } catch { throw MALError.decoding }
    }

    private func validToken() async throws -> OAuthToken {
        guard let token = try tokens.load() else { throw MALError.unauthorized }
        return token.expiresAt <= now() ? try await refresh(token) : token
    }

    private func refresh(_ token: OAuthToken) async throws -> OAuthToken {
        if let refreshing { return try await refreshing.value }
        let task = Task { [oauth, tokens] in
            do {
                let fresh = try await oauth.refresh(token)
                try? tokens.save(fresh)
                return fresh
            } catch MALError.unauthorized {
                // Another process may have refreshed with the same refresh token first.
                if let current = try? tokens.load(), current != token { return current }
                try? tokens.clear()
                throw MALError.unauthorized
            }
        }
        refreshing = task
        defer { refreshing = nil }
        return try await task.value
    }

    private static let rateLimitBackoff: [Duration] = [.seconds(1), .seconds(2)]

    private func send(_ request: URLRequest, accepting extra: Set<Int> = []) async throws -> Data {
        var token = try await validToken()
        var refreshed = false
        var rateLimitRetries = 0
        while true {
            var req = request
            req.setValue("Bearer \(token.accessToken)", forHTTPHeaderField: "Authorization")
            let (data, response) = try await http.perform(req)
            let code = response.statusCode
            if (200..<300).contains(code) || extra.contains(code) { return data }
            switch code {
            case 401 where !refreshed:
                refreshed = true
                token = try await refresh(token)
            case 401:
                try? tokens.clear()
                throw MALError.unauthorized
            case 429 where rateLimitRetries < Self.rateLimitBackoff.count:
                try await sleep(Self.rateLimitBackoff[rateLimitRetries])
                rateLimitRetries += 1
            case 429:
                throw MALError.rateLimited
            default:
                throw MALError.http(code)
            }
        }
    }
}
