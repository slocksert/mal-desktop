import SwiftUI

struct LoginView: View {
    let isWorking: Bool
    let error: String?
    let onLogin: () -> Void

    var body: some View {
        VStack(spacing: 14) {
            Spacer()
            AppIcon().frame(width: 72, height: 72)
            Text(verbatim: "MAL Desktop").font(.system(size: 20, weight: .bold))
            Text("Your MyAnimeList list always at hand,\nin the menu bar and on your desktop.")
                .font(.system(size: 13))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineSpacing(3)
            Button(action: onLogin) {
                Group {
                    if isWorking { ProgressView().controlSize(.small) } else { Text("Sign in with MyAnimeList") }
                }
                .font(.system(size: 14, weight: .semibold))
                .frame(maxWidth: .infinity, minHeight: 28)
            }
            .buttonStyle(.glassProminent)
            .controlSize(.large)
            .disabled(isWorking)
            .padding(.top, 8)
            if let error {
                Text(error).font(.system(size: 11)).foregroundStyle(.red)
            } else {
                Text("You'll authorize access on the MyAnimeList website.")
                    .font(.system(size: 11))
                    .foregroundStyle(.tertiary)
            }
            Spacer()
        }
        .padding(.horizontal, 32)
        .frame(width: Theme.panelWidth, height: 420)
    }
}

struct AppIcon: View {
    var body: some View {
        RoundedRectangle(cornerRadius: 18, style: .continuous)
            .fill(LinearGradient(colors: [Color(red: 0.18, green: 0.32, blue: 0.64), Color(red: 0.36, green: 0.49, blue: 0.98),
                                          Color(red: 0.70, green: 0.42, blue: 0.95)],
                                 startPoint: .topLeading, endPoint: .bottomTrailing))
            .overlay {
                Image(systemName: "play.rectangle")
                    .font(.system(size: 30, weight: .semibold))
                    .foregroundStyle(.white)
            }
            .shadow(color: Color(red: 0.18, green: 0.32, blue: 0.64).opacity(0.35), radius: 10, y: 6)
    }
}
