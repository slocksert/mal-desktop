import MALKit
import Observation

@MainActor @Observable
final class SearchModel {
    var query = ""
    private(set) var results: [SearchResult] = []
    private(set) var searched = ""
    private(set) var failed = false
    private(set) var topRated: [SearchResult] = []
    private(set) var topRatedFailed = false

    private let service: LibraryService

    init(service: LibraryService) {
        self.service = service
    }

    var trimmedQuery: String { query.trimmingCharacters(in: .whitespaces) }
    var showsTopRated: Bool { trimmedQuery.count < 3 }

    func runSearch() async {
        let q = trimmedQuery
        guard q.count >= 3 else { results = []; searched = ""; failed = false; return }
        guard q != searched || failed else { return }
        try? await Task.sleep(for: .milliseconds(400))
        guard !Task.isCancelled else { return }
        do {
            results = try await service.search(q)
            failed = false
        } catch {
            if error is CancellationError { return }
            failed = true
        }
        searched = q
    }

    func reset() {
        query = ""
        results = []
        searched = ""
        failed = false
        topRated = []
        topRatedFailed = false
    }

    func loadTopRated() async {
        guard topRated.isEmpty else { return }
        do {
            topRated = try await service.topRated()
            topRatedFailed = false
        } catch {
            topRatedFailed = !(error is CancellationError)
        }
    }
}
