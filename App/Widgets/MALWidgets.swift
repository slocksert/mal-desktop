import SwiftUI
import WidgetKit

@main
struct MALWidgets: WidgetBundle {
    var body: some Widget {
        WatchingWidget()
    }
}

struct WatchingWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "dev.slocksert.maldesktop.watching", provider: Provider()) { entry in
            WatchingWidgetView(entry: entry)
        }
        .configurationDisplayName("Watching")
        .description("What you're watching, with +1 right on your desktop.")
        .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
    }
}

struct WatchingWidgetView: View {
    let entry: LibraryWidgetEntry
    @Environment(\.widgetFamily) private var family

    var body: some View {
        switch family {
        case .systemSmall: SmallWidgetView(entry: entry)
        case .systemLarge: ListWidgetView(entry: entry, watchingLimit: 4, plannedLimit: 3)
        default: ListWidgetView(entry: entry, watchingLimit: 3, plannedLimit: 0)
        }
    }
}
