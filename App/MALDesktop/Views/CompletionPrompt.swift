import MALKit
import SwiftUI

struct CompletionPrompt: View {
    let entry: LibraryEntry
    let onComplete: (Int?) -> Void
    let onDismiss: () -> Void
    @State private var score = 0

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(entry.list.isRewatching ? "Finished rewatching \(entry.anime.title)?" : "Finished \(entry.anime.title)?")
                .font(.system(size: 14, weight: .bold))
            HStack {
                Text("Your score").font(.system(size: 13))
                Spacer()
                Text(Labels.score(score)).font(.system(size: 13, weight: .semibold)).foregroundStyle(.tint)
            }
            ScorePicker(score: score) { score = $0 }
            HStack {
                Button("Not now", action: onDismiss).buttonStyle(.glass)
                Spacer()
                Button("Mark as completed") { onComplete(score > 0 ? score : nil) }.buttonStyle(.glassProminent)
            }
        }
        .padding(16)
        .glassEffect(.regular, in: .rect(cornerRadius: 20))
        .padding(12)
        .onAppear { score = entry.list.score }
    }
}
