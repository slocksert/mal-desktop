import Foundation
import Testing
@testable import MALKit

private func tempDir() throws -> URL {
    let url = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
    return url
}

private let snapshot = LibrarySnapshot(entries: [entry(id: 1, watched: 8, total: 28), entry(id: 2, watched: 3, total: 12)],
                                       syncedAt: Date(timeIntervalSince1970: 1_800_000_000))

@Test func saveThenLoadRoundTrips() throws {
    let store = CacheStore(directory: try tempDir())
    #expect(store.load() == nil)
    try store.save(snapshot)
    #expect(store.load() == snapshot)
}

@Test func corruptFileLoadsNil() throws {
    let dir = try tempDir()
    try Data("{".utf8).write(to: dir.appendingPathComponent("library.json"))
    #expect(CacheStore(directory: dir).load() == nil)
}

@Test func applyingReplacesOnlyThatEntry() {
    var list = snapshot.entries[0].list
    list.watched = 9
    let next = snapshot.applying(animeID: 1, list: list)
    #expect(next.entries[0].list.watched == 9)
    #expect(next.entries[1] == snapshot.entries[1])
}

@Test func applyingUnknownIDIsNoOp() {
    #expect(snapshot.applying(animeID: 99, list: snapshot.entries[0].list) == snapshot)
}

@Test func removingDropsEntry() {
    #expect(snapshot.removing(animeID: 1).entries.map(\.id) == [2])
}

@Test func imageCacheSkipsExisting() async throws {
    let dir = try tempDir()
    let http = MockHTTP()
    http.stub("GET", "/b.jpg", data: Data([1, 2, 3]))
    let cache = ImageCache(directory: dir, http: http)
    let a = URL(string: "https://cdn.example/a.jpg")!
    let b = URL(string: "https://cdn.example/b.jpg")!
    try FileManager.default.createDirectory(at: cache.localURL(for: a).deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data([9]).write(to: cache.localURL(for: a))
    await cache.prefetch([a, b])
    #expect(http.requests.map(\.url) == [b])
    #expect(try Data(contentsOf: cache.localURL(for: b)) == Data([1, 2, 3]))
    #expect(cache.localURL(for: a).lastPathComponent.count == 64 + 4)
}
