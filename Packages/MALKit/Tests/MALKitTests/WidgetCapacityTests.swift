import Testing
@testable import MALKit

private let layout = WidgetCapacity(header: 18, row: 36, spacing: 6, sectionHeader: 16)

@Test func mediumHeightFitsTwoRowsAndReportsHidden() {
    let fit = layout.fit(height: 127, watching: 9, planned: 5, includesPlanned: false)
    #expect(fit == .init(watching: 2, planned: 0, hiddenWatching: 7))
}

@Test func fewWatchingLeaveRoomForPlannedInLarge() {
    let fit = layout.fit(height: 317, watching: 3, planned: 10, includesPlanned: true)
    #expect(fit == .init(watching: 3, planned: 3, hiddenWatching: 0))
}

@Test func overflowingWatchingLeavesNoPlanned() {
    let fit = layout.fit(height: 317, watching: 12, planned: 10, includesPlanned: true)
    #expect(fit == .init(watching: 7, planned: 0, hiddenWatching: 5))
}

@Test func everythingFitsWhenListsAreShort() {
    #expect(layout.fit(height: 127, watching: 1, planned: 0, includesPlanned: false) == .init(watching: 1, planned: 0, hiddenWatching: 0))
}

@Test func tinyHeightShowsNothing() {
    #expect(layout.fit(height: 20, watching: 4, planned: 4, includesPlanned: true) == .init(watching: 0, planned: 0, hiddenWatching: 4))
}
