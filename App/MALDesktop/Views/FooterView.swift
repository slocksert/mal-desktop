import MALKit
import SwiftUI

struct FooterView: View {
    let store: LibraryStore
    let onSignOut: () -> Void
    @State private var launchAtLogin = LaunchAtLogin.isEnabled

    var body: some View {
        HStack(spacing: 12) {
            TimelineView(.everyMinute) { context in
                Text(store.syncedAt.map { Labels.updatedAgo($0, now: context.date) } ?? String(localized: "Never updated"))
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Button { Task { await store.refresh() } } label: {
                Image(systemName: "arrow.clockwise")
                    .symbolEffect(.rotate, isActive: store.isRefreshing)
            }
            .buttonStyle(.borderless)
            .disabled(store.isRefreshing)
            Menu {
                Toggle("Open at login", isOn: $launchAtLogin)
                Divider()
                Button("Sign out", action: onSignOut)
                Button("Quit") { NSApp.terminate(nil) }
            } label: {
                Image(systemName: "ellipsis")
            }
            .menuStyle(.borderlessButton)
            .menuIndicator(.hidden)
            .fixedSize()
        }
        .foregroundStyle(.secondary)
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .overlay(alignment: .top) { Divider() }
        .onChange(of: launchAtLogin) { _, on in LaunchAtLogin.set(on) }
    }
}
