import MALKit
import SwiftUI

struct SearchView: View {
    let store: LibraryStore
    @Bindable var model: SearchModel
    let onSelect: (Anime) -> Void
    @FocusState private var focused: Bool

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass").foregroundStyle(.secondary)
                TextField("Search MyAnimeList", text: $model.query)
                    .textFieldStyle(.plain)
                    .focused($focused)
                if !model.query.isEmpty {
                    Button { model.query = "" } label: { Image(systemName: "xmark.circle.fill") }
                        .buttonStyle(.borderless)
                        .foregroundStyle(.tertiary)
                }
            }
            .font(.system(size: 13))
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(.fill.quaternary, in: .rect(cornerRadius: 10))
            .padding(.horizontal, 14)

            if model.showsTopRated { topRatedList } else { resultsList }
        }
        .onAppear { if model.query.isEmpty { focused = true } }
        .task(id: model.query) { await model.runSearch() }
        .task { await model.loadTopRated() }
    }

    @ViewBuilder private var topRatedList: some View {
        if model.topRatedFailed {
            ContentUnavailableView(LibraryStore.offlineMessage, systemImage: "wifi.slash").frame(maxHeight: .infinity)
        } else if model.topRated.isEmpty {
            ProgressView().controlSize(.small).frame(maxHeight: .infinity)
        } else {
            list(model.topRated, header: "Top rated on MyAnimeList")
        }
    }

    @ViewBuilder private var resultsList: some View {
        if model.failed {
            ContentUnavailableView(LibraryStore.offlineMessage, systemImage: "wifi.slash").frame(maxHeight: .infinity)
        } else if model.results.isEmpty && !model.searched.isEmpty {
            ContentUnavailableView("No results for “\(model.searched)”.", systemImage: "magnifyingglass").frame(maxHeight: .infinity)
        } else {
            list(model.results, header: nil)
        }
    }

    private func list(_ items: [SearchResult], header: LocalizedStringKey?) -> some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 2) {
                if let header {
                    Text(header)
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 8)
                        .padding(.top, 2)
                }
                ForEach(items) { result in
                    SearchRow(result: result, inList: store.entry(id: result.id)?.list.status ?? result.inList,
                              onAdd: { status in Task { await store.add(result.anime, status: status) } },
                              onSelect: { onSelect(result.anime) })
                }
            }
            .padding(.horizontal, 8)
            .padding(.bottom, 8)
        }
        .scrollIndicators(.never)
    }
}

struct SearchRow: View {
    let result: SearchResult
    let inList: ListStatus?
    let onAdd: (ListStatus) -> Void
    let onSelect: () -> Void
    @State private var hovering = false

    var body: some View {
        HStack(spacing: 12) {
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
                AddMenu(onAdd: onAdd)
            }
        }
        .padding(8)
        .background(hovering ? AnyShapeStyle(.fill.tertiary) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 14))
        .contentShape(.rect(cornerRadius: 14))
        .onHover { hovering = $0 }
        .onTapGesture(perform: onSelect)
    }
}

struct AddMenu: View {
    var prominent = false
    let onAdd: (ListStatus) -> Void

    var body: some View {
        let menu = Menu {
            ForEach(ListStatus.allCases, id: \.self) { status in
                Button(Labels.status(status)) { onAdd(status) }
            }
        } label: {
            Text("Add").font(.system(size: 12, weight: .semibold))
        } primaryAction: {
            onAdd(.planToWatch)
        }
        .menuStyle(.button)
        .fixedSize()
        if prominent { menu.buttonStyle(.glassProminent) } else { menu.buttonStyle(.glass) }
    }
}
