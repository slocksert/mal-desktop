import AppIntents
import Foundation
import MALKit
import WidgetKit

enum WidgetSync {
    static let incrementer = SnapshotIncrementer(cache: WidgetEnvironment.cache, service: WidgetEnvironment.api())
    static let changedNotification = "dev.slocksert.maldesktop.library-changed"

    static func notifyApp() {
        CFNotificationCenterPostNotification(CFNotificationCenterGetDarwinNotifyCenter(),
                                             CFNotificationName(changedNotification as CFString), nil, nil, true)
    }
}

struct IncrementEpisodeIntent: AppIntent {
    static let title: LocalizedStringResource = "Mark next episode"

    @Parameter(title: "Anime") var animeID: Int

    init() {}

    init(animeID: Int) { self.animeID = animeID }

    func perform() async throws -> some IntentResult {
        defer {
            WidgetCenter.shared.reloadAllTimelines()
            WidgetSync.notifyApp()
        }
        try await WidgetSync.incrementer.increment(animeID: animeID)
        return .result()
    }
}
