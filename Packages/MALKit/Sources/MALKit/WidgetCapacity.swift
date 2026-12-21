import Foundation

public struct WidgetCapacity: Sendable {
    public struct Fit: Equatable, Sendable {
        public var watching: Int
        public var planned: Int
        public var hiddenWatching: Int

        public init(watching: Int, planned: Int, hiddenWatching: Int) {
            self.watching = watching
            self.planned = planned
            self.hiddenWatching = hiddenWatching
        }
    }

    public var header: Double
    public var row: Double
    public var spacing: Double
    public var sectionHeader: Double

    public init(header: Double, row: Double, spacing: Double, sectionHeader: Double) {
        self.header = header
        self.row = row
        self.spacing = spacing
        self.sectionHeader = sectionHeader
    }

    public func fit(height: Double, watching: Int, planned: Int, includesPlanned: Bool) -> Fit {
        let available = height - header - spacing
        let shownWatching = min(watching, rows(in: available))
        var shownPlanned = 0
        if includesPlanned && planned > 0 && shownWatching == watching {
            let used = shownWatching > 0 ? Double(shownWatching) * row + Double(shownWatching - 1) * spacing + spacing : 0
            shownPlanned = min(planned, rows(in: available - used - sectionHeader - spacing))
        }
        return Fit(watching: shownWatching, planned: shownPlanned, hiddenWatching: watching - shownWatching)
    }

    private func rows(in height: Double) -> Int {
        guard height >= row else { return 0 }
        return Int((height + spacing) / (row + spacing))
    }
}
