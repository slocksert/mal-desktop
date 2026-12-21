import MALKit
import SwiftUI

enum PanelTab: Hashable {
    case list(ListStatus)
    case search

    var title: String {
        switch self {
        case .list(.planToWatch): String(localized: "Planned")
        case .list(.completed): String(localized: "Completed")
        case .list(.onHold): String(localized: "On Hold")
        case .list(.dropped): String(localized: "Dropped")
        case .list(.watching): String(localized: "Watching")
        case .search: String(localized: "Search")
        }
    }
}

struct PanelView: View {
    let model: AppModel
    @State private var tab: PanelTab = .list(.watching)
    @State private var detailID: Int?

    var body: some View {
        Group {
            if model.phase == .ready, let store = model.store {
                ready(store)
            } else {
                LoginView(isWorking: model.isSigningIn, error: model.loginError) {
                    Task { await model.signIn() }
                }
            }
        }
        .environment(\.imageCache, model.imageCache)
    }

    private func ready(_ store: LibraryStore) -> some View {
        ZStack(alignment: .bottom) {
            VStack(spacing: 0) {
                if let detailID {
                    ScrollView {
                        DetailView(store: store, animeID: detailID, backTitle: tab.title) {
                            withAnimation(.snappy) { self.detailID = nil }
                        }
                    }
                    .scrollIndicators(.never)
                    .transition(.move(edge: .trailing).combined(with: .opacity))
                } else {
                    TabsBar(tab: $tab).padding(EdgeInsets(top: 14, leading: 14, bottom: 10, trailing: 14))
                    switch tab {
                    case .list(let status):
                        LibraryListView(store: store, status: status) { id in
                            withAnimation(.snappy) { detailID = id }
                        }
                    case .search:
                        SearchView(store: store, search: model.search)
                    }
                }
                if let message = store.errorMessage {
                    ErrorBanner(message: message) { store.errorMessage = nil }
                }
                FooterView(store: store, onSignOut: model.signOut)
            }
            if let id = store.pendingCompletion, let entry = store.entry(id: id) {
                CompletionPrompt(entry: entry,
                                 onComplete: { score in Task { await store.complete(animeID: id, score: score) } },
                                 onDismiss: { store.pendingCompletion = nil })
                    .padding(.bottom, 44)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .frame(width: Theme.panelWidth, height: Theme.panelHeight)
        .animation(.snappy, value: store.pendingCompletion)
        .task { await model.panelOpened() }
    }
}

struct TabsBar: View {
    @Binding var tab: PanelTab

    var body: some View {
        HStack(spacing: 8) {
            Picker("List", selection: $tab) {
                Text("Watching").tag(PanelTab.list(.watching))
                Text("Planned").tag(PanelTab.list(.planToWatch))
                Text("Completed").tag(PanelTab.list(.completed))
                Text("Search").tag(PanelTab.search)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            Menu {
                Button("On Hold") { tab = .list(.onHold) }
                Button("Dropped") { tab = .list(.dropped) }
            } label: {
                Image(systemName: "line.3.horizontal.decrease")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
            .help("More lists")
        }
    }
}

struct ErrorBanner: View {
    let message: String
    let onDismiss: () -> Void

    var body: some View {
        Label(message, systemImage: "exclamationmark.triangle.fill")
            .font(.system(size: 11, weight: .medium))
            .foregroundStyle(.orange)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, 16)
            .padding(.vertical, 6)
            .task {
                try? await Task.sleep(for: .seconds(4))
                onDismiss()
            }
    }
}
