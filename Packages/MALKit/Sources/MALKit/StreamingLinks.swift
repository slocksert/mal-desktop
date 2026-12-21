import Foundation

public enum StreamingLinks {
    public static func crunchyrollSearch(for anime: Anime) -> URL {
        let english = anime.englishTitle?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let query = english.isEmpty ? anime.title : english
        var allowed = CharacterSet.urlQueryAllowed
        allowed.remove(charactersIn: "&=+#")
        var components = URLComponents(string: "https://www.crunchyroll.com/search")!
        components.percentEncodedQuery = "q=" + (query.addingPercentEncoding(withAllowedCharacters: allowed) ?? "")
        return components.url!
    }
}

extension StreamingLinks {
    public static func crunchyrollURL(fromMALPage html: String) -> URL? {
        let anchor = /<a\s[^>]*title="Crunchyroll"[^>]*>/
        for match in html.matches(of: anchor) {
            guard let href = match.output.firstMatch(of: /href="([^"]+)"/)?.output.1 else { continue }
            if let url = unwrap(String(href).replacingOccurrences(of: "&amp;", with: "&")) { return url }
        }
        return nil
    }

    private static func unwrap(_ link: String) -> URL? {
        var current = link
        for _ in 0..<3 {
            guard var components = URLComponents(string: current), let host = components.host?.lowercased() else { return nil }
            if host == "crunchyroll.com" || host.hasSuffix(".crunchyroll.com") {
                components.scheme = "https"
                return components.url
            }
            let redirectKey = host.hasSuffix("justwatch.com") ? "r" : host.hasSuffix("pxf.io") ? "u" : nil
            guard let redirectKey, let next = components.queryItems?.first(where: { $0.name == redirectKey })?.value else { return nil }
            current = next
        }
        return nil
    }
}

public actor CrunchyrollResolver {
    private let http: HTTPClient
    private var cache: [Int: URL] = [:]

    public init(http: HTTPClient = URLSession.shared) {
        self.http = http
    }

    public func url(for anime: Anime) async -> URL {
        if let cached = cache[anime.id] { return cached }
        var request = URLRequest(url: URL(string: "https://myanimelist.net/anime/\(anime.id)")!)
        request.setValue("MALDesktop/1.0", forHTTPHeaderField: "User-Agent")
        request.timeoutInterval = 8
        guard let (data, response) = try? await http.send(request), response.statusCode == 200,
              let direct = StreamingLinks.crunchyrollURL(fromMALPage: String(decoding: data, as: UTF8.self))
        else { return StreamingLinks.crunchyrollSearch(for: anime) }
        cache[anime.id] = direct
        return direct
    }
}
