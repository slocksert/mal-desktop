import CryptoKit
import Foundation

public struct ImageCache: Sendable {
    public let directory: URL
    private let http: HTTPClient

    public init(directory: URL, http: HTTPClient) {
        self.directory = directory
        self.http = http
    }

    public func localURL(for remote: URL) -> URL {
        let hash = SHA256.hash(data: Data(remote.absoluteString.utf8)).map { String(format: "%02x", $0) }.joined()
        return directory.appendingPathComponent("covers").appendingPathComponent("\(hash).jpg")
    }

    public func prefetch(_ remotes: [URL]) async {
        let fm = FileManager.default
        try? fm.createDirectory(at: directory.appendingPathComponent("covers"), withIntermediateDirectories: true)
        for remote in remotes where !fm.fileExists(atPath: localURL(for: remote).path) {
            guard let (data, response) = try? await http.send(URLRequest(url: remote)),
                  (200..<300).contains(response.statusCode) else { continue }
            try? data.write(to: localURL(for: remote), options: .atomic)
        }
    }
}
