import MALKit
import SwiftUI

@main
struct MALDesktopApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        MenuBarExtra {
            PanelView(model: model)
        } label: {
            MenuBarLabel(count: model.newEpisodeCount)
        }
        .menuBarExtraStyle(.window)
    }
}

struct MenuBarLabel: View {
    let count: Int

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "play.rectangle")
            if count > 0 { Text(verbatim: "\(count)") }
        }
    }
}
