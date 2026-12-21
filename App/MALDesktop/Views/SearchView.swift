import MALKit
import SwiftUI

struct SearchView: View {
    let store: LibraryStore
    let search: @Sendable (String) async throws -> [SearchResult]
    @State private var query = ""
    @State private var results: [SearchResult] = []
    @State private var searched = ""
    @State private var failed = false
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Search MyAnimeList", text: $query)
                    .textFieldStyle(.plain)
                    .focused($focused)
                if !query.isEmpty {
                    Button { query = "" } label: { Image(systemName: "xmark.circle.fill") }
                        .buttonStyle(.borderless)
                        .foregroundStyle(.tertiary)
                }
            }
            .font(.system(size: 13))
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(.fill.quaternary, in: .rect(cornerRadius: 10))
            .padding(.horizontal, 14)

            resultsList
        }
        .onAppear { focused = true }
        .task(id: query) {
            let q = query.trimmingCharacters(in: .whitespaces)
            guard q.count >= 3 else { results = []; searched = ""; return }
            try? await Task.sleep(for: .milliseconds(400))
            guard !Task.isCancelled else { return }
            do {
                results = try await search(q)
                failed = false
            } catch {
                failed = !(error is CancellationError)
            }
            searched = q
        }
    }

    @ViewBuilder private var resultsList: some View {
        if failed {
            ContentUnavailableView(LibraryStore.offlineMessage, systemImage: "wifi.slash").frame(maxHeight: .infinity)
        } else if results.isEmpty && !searched.isEmpty {
            ContentUnavailableView("No results for “\(searched)”.", systemImage: "magnifyingglass").frame(maxHeight: .infinity)
        } else {
            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(results) { result in row(result) }
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 8)
            }
            .scrollIndicators(.never)
        }
    }

    private func row(_ result: SearchResult) -> some View {
        let inList = store.entry(id: result.id)?.list.status ?? result.inList
        return HStack(spacing: 12) {
            CoverImage(anime: result.anime, width: 40, height: 56, radius: 7)
            VStack(alignment: .leading, spacing: 3) {
                Text(result.anime.title).font(.system(size: 13, weight: .semibold)).fixedSize(horizontal: false, vertical: true)
                HStack(spacing: 6) {
                    Text(Labels.searchMeta(result.anime)).foregroundStyle(.secondary)
                    Text(Labels.mean(result.anime.mean)).foregroundStyle(.orange)
                }
                .font(.system(size: 11, weight: .medium))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if let inList {
                Label(Labels.shortStatus(inList), systemImage: "checkmark")
                    .labelStyle(.titleAndIcon)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(.tertiary)
            } else {
                Menu {
                    ForEach(ListStatus.allCases, id: \.self) { status in
                        Button(Labels.status(status)) { Task { await store.add(result.anime, status: status) } }
                    }
                } label: {
                    Text("Add").font(.system(size: 12, weight: .semibold))
                } primaryAction: {
                    Task { await store.add(result.anime) }
                }
                .menuStyle(.button)
                .buttonStyle(.glass)
                .fixedSize()
            }
        }
        .padding(8)
    }
}
