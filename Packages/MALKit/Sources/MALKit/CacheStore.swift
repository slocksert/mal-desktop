import Foundation

public struct LibrarySnapshot: Codable, Equatable, Sendable {
    public var entries: [LibraryEntry]
    public var syncedAt: Date

    public init(entries: [LibraryEntry], syncedAt: Date) {
        self.entries = entries
        self.syncedAt = syncedAt
    }

    public func applying(animeID: Int, list: MyListStatus) -> LibrarySnapshot {
        var copy = self
        if let i = copy.entries.firstIndex(where: { $0.id == animeID }) { copy.entries[i].list = list }
        return copy
    }

    public func removing(animeID: Int) -> LibrarySnapshot {
        var copy = self
        copy.entries.removeAll { $0.id == animeID }
        return copy
    }
}

public struct CacheStore: Sendable {
    public let directory: URL

    public init(directory: URL) { self.directory = directory }

    private var fileURL: URL { directory.appendingPathComponent("library.json") }

    public func load() -> LibrarySnapshot? {
        guard let data = try? Data(contentsOf: fileURL) else { return nil }
        return try? JSONDecoder().decode(LibrarySnapshot.self, from: data)
    }

    public func save(_ snapshot: LibrarySnapshot) throws {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try JSONEncoder().encode(snapshot).write(to: fileURL, options: .atomic)
    }

    public func clear() {
        try? FileManager.default.removeItem(at: fileURL)
    }

    public static func appGroupDirectory(groupID: String) -> URL {
        FileManager.default.containerURL(forSecurityApplicationGroupIdentifier: groupID)
            ?? FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
                .appendingPathComponent("MALDesktop")
    }
}
