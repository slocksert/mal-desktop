import AppKit
import MALKit
import SwiftUI
import WidgetKit

struct WidgetCover: View {
    let anime: Anime
    let width: CGFloat?
    let height: CGFloat?
    var radius: CGFloat = 5

    var body: some View {
        content
            .frame(width: width, height: height)
            .clipShape(.rect(cornerRadius: radius))
    }

    @ViewBuilder private var content: some View {
        if let remote = anime.coverURL,
           let image = NSImage(contentsOf: WidgetEnvironment.imageCache.localURL(for: remote)) {
            Image(nsImage: image).resizable().scaledToFill()
        } else {
            LinearGradient(colors: [Color(red: 0.17, green: 0.23, blue: 0.40), Color(red: 0.56, green: 0.72, blue: 0.87)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
        }
    }
}

struct WidgetRow: View {
    let entry: LibraryEntry
    let date: Date
    let showsIncrement: Bool

    var body: some View {
        HStack(spacing: 10) {
            WidgetCover(anime: entry.anime, width: 26, height: 36)
            VStack(alignment: .leading, spacing: 1) {
                Text(entry.anime.title).font(.system(size: 12, weight: .semibold)).lineLimit(1)
                Text(meta).font(.system(size: 10, weight: .medium)).foregroundStyle(.secondary).lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            if showsIncrement && !isCaughtUp(entry) {
                Button(intent: IncrementEpisodeIntent(animeID: entry.id)) {
                    Text(verbatim: "+1").font(.system(size: 11, weight: .bold))
                }
                .buttonStyle(.glass)
                .controlSize(.small)
            }
        }
    }

    private var meta: String {
        guard showsIncrement else { return Labels.searchMeta(entry.anime) }
        if isCaughtUp(entry) { return Labels.progress(entry) }
        var parts = ["\(entry.list.isRewatching ? "↻ " : "")ep \(entry.list.watched + 1)"]
        if let hint = Labels.hint(entry, now: date) {
            switch hint {
            case .lastEpisode: parts.append(String(localized: "last ep"))
            case .newEpisode(let weekday): parts.append(weekday)
            }
        }
        return parts.joined(separator: " · ")
    }
}

struct SmallWidgetView: View {
    let entry: LibraryWidgetEntry

    var body: some View {
        if let item = entry.watching.first {
            VStack(alignment: .leading, spacing: 2) {
                HStack {
                    Spacer()
                    if !isCaughtUp(item) {
                    Button(intent: IncrementEpisodeIntent(animeID: item.id)) {
                        Text(verbatim: "+1").font(.system(size: 13, weight: .bold))
                    }
                    .buttonStyle(.glass)
                    }
                }
                Spacer()
                Text(item.anime.title).font(.system(size: 14, weight: .bold)).lineLimit(2)
                Text(next(item)).font(.system(size: 11, weight: .medium)).opacity(0.75)
                if item.anime.numEpisodes > 0 {
                    ProgressView(value: Double(item.list.watched), total: Double(item.anime.numEpisodes))
                        .progressViewStyle(.linear)
                        .tint(.white)
                }
            }
            .foregroundStyle(.white)
            .containerBackground(for: .widget) {
                ZStack {
                    WidgetCover(anime: item.anime, width: nil, height: nil, radius: 0)
                    LinearGradient(colors: [.clear, .black.opacity(0.7)], startPoint: UnitPoint(x: 0.5, y: 0.3), endPoint: .bottom)
                }
            }
        } else {
            EmptyWidget(loggedIn: entry.loggedIn).containerBackground(.fill.tertiary, for: .widget)
        }
    }

    private func next(_ item: LibraryEntry) -> String {
        if isCaughtUp(item) { return Labels.progress(item) }
        var text = String(localized: "Next: ep \(item.list.watched + 1)")
        if let date = EpisodeSchedule.nextBroadcast(for: item.anime, after: entry.date) { text += " · \(Labels.weekday(date))" }
        return text
    }
}

struct ListWidgetView: View {
    let entry: LibraryWidgetEntry
    let includesPlanned: Bool

    private static let capacity = WidgetCapacity(header: 18, row: 36, spacing: 6, sectionHeader: 16)

    var body: some View {
        if !entry.loggedIn || (entry.watching.isEmpty && entry.planned.isEmpty) {
            EmptyWidget(loggedIn: entry.loggedIn).containerBackground(.fill.tertiary, for: .widget)
        } else {
            GeometryReader { geo in
                let fit = Self.capacity.fit(height: geo.size.height, watching: entry.watching.count,
                                            planned: entry.planned.count, includesPlanned: includesPlanned)
                VStack(alignment: .leading, spacing: Self.capacity.spacing) {
                    header(hidden: fit.hiddenWatching)
                    ForEach(entry.watching.prefix(fit.watching)) {
                        WidgetRow(entry: $0, date: entry.date, showsIncrement: true).frame(height: Self.capacity.row)
                    }
                    if fit.planned > 0 {
                        VStack(alignment: .leading, spacing: 2) {
                            Divider()
                            Text("Plan to Watch").font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                        }
                        .frame(height: Self.capacity.sectionHeader)
                        ForEach(entry.planned.prefix(fit.planned)) {
                            WidgetRow(entry: $0, date: entry.date, showsIncrement: false).frame(height: Self.capacity.row)
                        }
                    }
                    Spacer(minLength: 0)
                }
            }
            .containerBackground(.fill.tertiary, for: .widget)
        }
    }

    private func header(hidden: Int) -> some View {
        HStack(spacing: 6) {
            Text("Watching").font(.system(size: 13, weight: .bold))
            if hidden > 0 {
                Text(verbatim: "+\(hidden)")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if entry.newCount > 0 {
                Text(entry.newCount == 1 ? String(localized: "\(entry.newCount) new ep") : String(localized: "\(entry.newCount) new eps"))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.tint)
            }
        }
        .frame(height: Self.capacity.header)
    }
}

struct EmptyWidget: View {
    let loggedIn: Bool

    var body: some View {
        Text(loggedIn ? String(localized: "Nothing in Watching.") : String(localized: "Sign in to MAL Desktop from the menu bar."))
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

func isCaughtUp(_ entry: LibraryEntry) -> Bool {
    entry.anime.numEpisodes > 0 && entry.list.watched >= entry.anime.numEpisodes
}
