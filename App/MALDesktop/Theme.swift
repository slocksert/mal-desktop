import SwiftUI

enum Theme {
    static let panelWidth: CGFloat = 380
    static let panelHeight: CGFloat = 580
    static let lastEpisode = Color.orange

    static let placeholderGradients: [[Color]] = [
        [Color(red: 0.17, green: 0.23, blue: 0.40), Color(red: 0.56, green: 0.72, blue: 0.87)],
        [Color(red: 0.91, green: 0.27, blue: 0.38), Color(red: 0.10, green: 0.10, blue: 0.18)],
        [Color(red: 0.24, green: 0.49, blue: 0.35), Color(red: 0.85, green: 0.77, blue: 0.63)],
        [Color(red: 0.18, green: 0.18, blue: 0.18), Color(red: 0.48, green: 0.78, blue: 0.49)],
        [Color(red: 0.95, green: 0.65, blue: 0.25), Color(red: 0.23, green: 0.12, blue: 0.17)],
        [Color(red: 0.12, green: 0.31, blue: 0.47), Color(red: 0.36, green: 0.75, blue: 0.92)],
    ]
}

extension View {
    func card() -> some View {
        padding(14).background(.fill.quaternary, in: .rect(cornerRadius: 16))
    }
}
