import MALKit
import SwiftUI

struct DetailView: View {
    let store: LibraryStore
    let anime: Anime
    let backTitle: String
    let onBack: () -> Void
    @Environment(\.openURL) private var openURL
    @State private var confirmRemove = false
    @State private var openingCrunchyroll = false
    @State private var episodeDraft = ""
    @FocusState private var editingEpisodes: Bool

    var body: some View {
        Group {
            if let entry = store.entry(id: anime.id) {
                content(entry)
            } else {
                preview
            }
        }
        .task(id: anime.id) { _ = await Streaming.crunchyroll.url(for: anime) }
    }

    private var backBar: some View {
        HStack {
            Button(action: onBack) {
                Label(backTitle, systemImage: "chevron.left").font(.system(size: 14, weight: .semibold))
            }
            .buttonStyle(.borderless)
            Spacer()
        }
        .padding(EdgeInsets(top: 14, leading: 12, bottom: 6, trailing: 16))
    }

    private var preview: some View {
        VStack(alignment: .leading, spacing: 0) {
            backBar
            hero(anime).padding(EdgeInsets(top: 8, leading: 16, bottom: 12, trailing: 16))
            VStack(spacing: 10) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Not in your list").font(.system(size: 13, weight: .semibold))
                        Text(Labels.mean(anime.mean)).font(.system(size: 12, weight: .medium)).foregroundStyle(.orange)
                    }
                    Spacer()
                    AddMenu(prominent: true) { status in Task { await store.add(anime, status: status) } }
                        .controlSize(.large)
                }
                .card()
                crunchyrollButton(anime)
                openOnMALButton(anime)
                    .buttonStyle(.glass)
                    .font(.system(size: 12, weight: .semibold))
            }
            .padding(EdgeInsets(top: 4, leading: 12, bottom: 12, trailing: 12))
        }
    }

    private func crunchyrollButton(_ anime: Anime) -> some View {
        Button {
            openingCrunchyroll = true
            Task {
                openURL(await Streaming.crunchyroll.url(for: anime))
                openingCrunchyroll = false
            }
        } label: {
            HStack(spacing: 6) {
                if openingCrunchyroll {
                    ProgressView().controlSize(.small)
                } else {
                    Image(systemName: "play.fill")
                }
                Text("Watch on Crunchyroll")
            }
            .frame(maxWidth: .infinity)
        }
        .buttonStyle(.glassProminent)
        .disabled(openingCrunchyroll)
        .tint(Color(red: 0.96, green: 0.46, blue: 0.13))
        .font(.system(size: 12, weight: .semibold))
    }

    private func openOnMALButton(_ anime: Anime) -> some View {
        Button {
            openURL(URL(string: "https://myanimelist.net/anime/\(anime.id)")!)
        } label: {
            Label("Open on MAL", systemImage: "arrow.up.right").frame(maxWidth: .infinity)
        }
    }

    private func content(_ entry: LibraryEntry) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            backBar

            hero(entry.anime).padding(EdgeInsets(top: 8, leading: 16, bottom: 12, trailing: 16))

            VStack(spacing: 10) {
                progressCard(entry)
                statusCard(entry)
                crunchyrollButton(entry.anime)
                if confirmRemove {
                    removeConfirmation(entry)
                } else {
                    HStack(spacing: 8) {
                        openOnMALButton(entry.anime)
                            .buttonStyle(.glass)
                        Button(role: .destructive) { withAnimation(.snappy) { confirmRemove = true } } label: {
                            Text("Remove from list").frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.glass)
                        .tint(.red)
                    }
                    .font(.system(size: 12, weight: .semibold))
                }
            }
            .padding(EdgeInsets(top: 4, leading: 12, bottom: 12, trailing: 12))
        }
    }

    private func removeConfirmation(_ entry: LibraryEntry) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Remove \(entry.anime.title) from your list?")
                .font(.system(size: 13, weight: .semibold))
                .fixedSize(horizontal: false, vertical: true)
            HStack(spacing: 8) {
                Button { withAnimation(.snappy) { confirmRemove = false } } label: {
                    Text("Cancel").frame(maxWidth: .infinity)
                }
                .buttonStyle(.glass)
                Button(role: .destructive) {
                    onBack()
                    Task { await store.remove(animeID: entry.id) }
                } label: {
                    Text("Remove").frame(maxWidth: .infinity)
                }
                .buttonStyle(.glassProminent)
                .tint(.red)
            }
            .font(.system(size: 12, weight: .semibold))
        }
        .card()
    }

    private func hero(_ anime: Anime) -> some View {
        HStack(alignment: .top, spacing: 14) {
            CoverImage(anime: anime, width: 92, height: 132, radius: 12)
            VStack(alignment: .leading, spacing: 6) {
                Text(anime.title).font(.system(size: 18, weight: .bold)).fixedSize(horizontal: false, vertical: true)
                if let english = anime.englishTitle, english != anime.title {
                    Text(english).font(.system(size: 12)).foregroundStyle(.secondary)
                }
                Text(Labels.detailMeta(anime)).font(.system(size: 11, weight: .medium)).foregroundStyle(.tertiary)
                if let next = EpisodeSchedule.nextBroadcast(for: anime, after: .now) {
                    Text("New ep every \(Labels.weekday(next))")
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(.tint)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 3)
                        .background(.tint.opacity(0.15), in: .capsule)
                }
            }
            .padding(.top, 4)
        }
    }

    private func progressCard(_ entry: LibraryEntry) -> some View {
        let total = entry.anime.numEpisodes
        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    if entry.list.isRewatching {
                        Label(Labels.rewatching(), systemImage: "arrow.counterclockwise")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(.tint)
                    } else {
                        Text("Progress").font(.system(size: 11, weight: .semibold)).foregroundStyle(.secondary)
                    }
                    HStack(alignment: .firstTextBaseline, spacing: 4) {
                        episodeField(entry)
                        Text(verbatim: "/ \(total > 0 ? String(total) : "?") eps").font(.system(size: 14, weight: .medium)).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if entry.list.status == .completed && !entry.list.isRewatching {
                    Button { Task { await store.startRewatch(animeID: entry.id) } } label: {
                        Label("Rewatch", systemImage: "arrow.counterclockwise").font(.system(size: 13, weight: .semibold))
                    }
                    .buttonStyle(.glassProminent)
                } else {
                    Button { Task { await store.setWatched(animeID: entry.id, to: entry.list.watched - 1) } } label: {
                        Image(systemName: "minus").frame(width: 18, height: 18)
                    }
                    .buttonStyle(.glass)
                    .disabled(entry.list.watched == 0)
                    Button { Task { await store.incrementEpisode(animeID: entry.id) } } label: {
                        Text(verbatim: "+1").font(.system(size: 15, weight: .bold)).frame(height: 18).padding(.horizontal, 6)
                    }
                    .buttonStyle(.glassProminent)
                    .disabled(total > 0 && entry.list.watched >= total)
                }
            }
            .controlSize(.large)
            if total > 0 {
                ProgressView(value: Double(entry.list.watched), total: Double(total)).progressViewStyle(.linear)
            }
            if entry.list.isRewatching || entry.list.timesRewatched > 0 {
                HStack {
                    if entry.list.timesRewatched > 0 {
                        Text(Labels.timesRewatched(entry.list.timesRewatched))
                            .font(.system(size: 11, weight: .medium))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    if entry.list.isRewatching {
                        Button("Stop rewatching") { Task { await store.stopRewatch(animeID: entry.id) } }
                            .buttonStyle(.borderless)
                            .font(.system(size: 11, weight: .semibold))
                    }
                }
            }
        }
        .card()
    }

    private func episodeField(_ entry: LibraryEntry) -> some View {
        TextField("Episodes watched", text: $episodeDraft)
            .labelsHidden()
            .textFieldStyle(.plain)
            .font(.system(size: 28, weight: .bold))
            .monospacedDigit()
            .multilineTextAlignment(.center)
            .frame(width: CGFloat(max(2, episodeDraft.count)) * 18 + 10)
            .padding(.vertical, 1)
            .background(editingEpisodes ? AnyShapeStyle(.fill.secondary) : AnyShapeStyle(.fill.quaternary), in: .rect(cornerRadius: 8))
            .focused($editingEpisodes)
            .help("Click to type how many episodes you've watched")
            .onAppear { episodeDraft = String(entry.list.watched) }
            .onChange(of: entry.list.watched) { _, watched in
                if !editingEpisodes { episodeDraft = String(watched) }
            }
            .onChange(of: episodeDraft) { _, text in
                let digits = String(text.filter(\.isNumber).prefix(5))
                if digits != text { episodeDraft = digits }
            }
            .onSubmit { commitEpisodes(entry) }
            .onChange(of: editingEpisodes) { _, editing in
                if !editing { commitEpisodes(entry) }
            }
    }

    private func commitEpisodes(_ entry: LibraryEntry) {
        guard let typed = Int(episodeDraft) else {
            episodeDraft = String(entry.list.watched)
            return
        }
        let total = entry.anime.numEpisodes
        let target = total > 0 ? min(typed, total) : typed
        episodeDraft = String(target)
        editingEpisodes = false
        Task { await store.setWatched(animeID: entry.id, to: target) }
    }

    private func statusCard(_ entry: LibraryEntry) -> some View {
        VStack(spacing: 0) {
            HStack {
                Text("Status").font(.system(size: 13))
                Spacer()
                Picker("Status", selection: Binding(get: { entry.list.status },
                                                     set: { s in Task { await store.setStatus(animeID: entry.id, s) } })) {
                    ForEach(ListStatus.allCases, id: \.self) { Text(Labels.status($0)).tag($0) }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .fixedSize()
            }
            .padding(.vertical, 8)
            Divider()
            VStack(spacing: 8) {
                HStack {
                    Text("Your score").font(.system(size: 13))
                    Spacer()
                    Text(Labels.score(entry.list.score)).font(.system(size: 13, weight: .semibold)).foregroundStyle(.tint)
                }
                ScorePicker(score: entry.list.score) { s in Task { await store.setScore(animeID: entry.id, s) } }
            }
            .padding(.vertical, 10)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 4)
        .background(.fill.quaternary, in: .rect(cornerRadius: 16))
    }
}
