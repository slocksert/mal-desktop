import MALKit
import SwiftUI

struct LibraryListView: View {
    let store: LibraryStore
    let status: ListStatus
    let onSelect: (Int) -> Void

    var body: some View {
        let entries = store.entries(in: status)
        if entries.isEmpty {
            ContentUnavailableView("Nothing here yet.", systemImage: "tray")
                .frame(maxHeight: .infinity)
        } else {
            ScrollView {
                LazyVStack(spacing: 2) {
                    ForEach(entries) { entry in
                        AnimeRow(entry: entry, showsIncrement: status == .watching,
                                 onIncrement: { Task { await store.incrementEpisode(animeID: entry.id) } },
                                 onSelect: { onSelect(entry.id) })
                    }
                }
                .padding(.horizontal, 8)
                .padding(.bottom, 8)
            }
            .scrollIndicators(.never)
        }
    }
}
