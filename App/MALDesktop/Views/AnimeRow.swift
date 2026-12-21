import MALKit
import SwiftUI

struct AnimeRow: View {
    let entry: LibraryEntry
    let showsIncrement: Bool
    let onIncrement: () -> Void
    let onSelect: () -> Void
    @State private var hovering = false
    @Environment(\.openURL) private var openURL

    var body: some View {
        HStack(spacing: 12) {
            CoverImage(anime: entry.anime, width: 44, height: 62, radius: 8)
            VStack(alignment: .leading, spacing: 4) {
                Text(entry.anime.title)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                meta
                if entry.anime.numEpisodes > 0 {
                    ProgressView(value: Double(entry.list.watched), total: Double(entry.anime.numEpisodes))
                        .progressViewStyle(.linear)
                        .controlSize(.mini)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if showsIncrement {
                IncrementButton(prominent: hovering, action: onIncrement)
            }
        }
        .padding(8)
        .background(hovering ? AnyShapeStyle(.fill.tertiary) : AnyShapeStyle(.clear), in: .rect(cornerRadius: 14))
        .contentShape(.rect(cornerRadius: 14))
        .onHover { hovering = $0 }
        .onTapGesture(perform: onSelect)
        .contextMenu {
            Button("Watch on Crunchyroll", systemImage: "play.fill") {
                Task { openURL(await Streaming.crunchyroll.url(for: entry.anime)) }
            }
            Button("Open on MAL", systemImage: "arrow.up.right") {
                openURL(URL(string: "https://myanimelist.net/anime/\(entry.anime.id)")!)
            }
        }
    }

    private var meta: some View {
        TimelineView(.everyMinute) { context in
            HStack(spacing: 6) {
                if entry.list.isRewatching {
                    Image(systemName: "arrow.counterclockwise").foregroundStyle(.tint).help(Labels.rewatching())
                }
                Text(Labels.progress(entry)).foregroundStyle(.secondary)
                if entry.list.shelf == .watching, let hint = Labels.hint(entry, now: context.date) {
                    Text(verbatim: "·").foregroundStyle(.tertiary)
                    Text(Labels.hintText(hint))
                        .foregroundStyle(hint == .lastEpisode ? AnyShapeStyle(Theme.lastEpisode) : AnyShapeStyle(.tint))
                }
            }
            .font(.system(size: 11, weight: .medium))
        }
    }
}

struct IncrementButton: View {
    var prominent = false
    var compact = false
    let action: () -> Void

    var body: some View {
        if prominent {
            Button(action: action) { label }.buttonStyle(.glassProminent)
        } else {
            Button(action: action) { label }.buttonStyle(.glass)
        }
    }

    private var label: some View {
        Text(verbatim: "+1")
            .font(.system(size: compact ? 11 : 13, weight: .bold))
            .padding(.horizontal, compact ? 2 : 4)
    }
}
