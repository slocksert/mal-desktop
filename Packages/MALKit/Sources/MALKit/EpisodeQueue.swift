import Foundation

/// Episode counts the widget marked, waiting for the app to send them to MAL (the widget holds no login).
public struct EpisodeQueue: Sendable {
    public let directory: URL

    public init(directory: URL) { self.directory = directory }

    private var fileURL: URL { directory.appendingPathComponent("pending-episodes.json") }

    public func load() -> [Int: Int] {
        guard let data = try? Data(contentsOf: fileURL) else { return [:] }
        return (try? JSONDecoder().decode([Int: Int].self, from: data)) ?? [:]
    }

    public func record(animeID: Int, watched: Int) throws {
        var queued = load()
        queued[animeID] = watched
        try save(queued)
    }

    /// Drops what was sent, keeping any anime the widget marked again in the meantime.
    public func remove(_ sent: [Int: Int]) {
        var queued = load()
        for (id, watched) in sent where queued[id] == watched { queued[id] = nil }
        try? save(queued)
    }

    public func clear() {
        try? FileManager.default.removeItem(at: fileURL)
    }

    private func save(_ queued: [Int: Int]) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try JSONEncoder().encode(queued).write(to: fileURL, options: .atomic)
    }
}
