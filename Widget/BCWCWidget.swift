import SwiftUI
import WidgetKit

// The BCWC desktop widget. macOS decides when it refreshes (asked for every 15 minutes),
// so it is a glance at the weather, not a warning system: the menu bar app's alert
// notifications stay the fast path for warnings.

struct BCWCEntry: TimelineEntry {
    let date: Date
    let data: WidgetData?
    let stale: Bool
}

struct BCWCProvider: TimelineProvider {
    func placeholder(in context: Context) -> BCWCEntry {
        BCWCEntry(date: Date(), data: WidgetCache.load() ?? .sample, stale: false)
    }

    func getSnapshot(in context: Context, completion: @escaping (BCWCEntry) -> Void) {
        if context.isPreview, let cached = WidgetCache.load() {
            completion(BCWCEntry(date: Date(), data: cached, stale: false))
            return
        }
        Task { completion(await entry()) }
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<BCWCEntry>) -> Void) {
        Task {
            let current = await entry()
            let next = Date().addingTimeInterval(current.stale ? 5 * 60 : 15 * 60)
            completion(Timeline(entries: [current], policy: .after(next)))
        }
    }

    private func entry() async -> BCWCEntry {
        let town = WidgetTown.currentID
        do {
            let data = try await WidgetFeed.load(town: town)
            WidgetCache.save(data)
            return BCWCEntry(date: Date(), data: data, stale: false)
        } catch {
            // Keep the last good numbers (if they are for the same town) and mark them.
            let cached = WidgetCache.load()
            let sameTown = cached?.townName == WidgetTown.names[town]
            return BCWCEntry(date: Date(), data: sameTown ? cached : nil, stale: true)
        }
    }
}

struct BCWCWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: BCWCEntry

    var body: some View {
        BCWCWidgetView(data: entry.data, stale: entry.stale, size: size)
            .containerBackground(for: .widget) { Palette.page }
            .widgetURL(entry.data?.alerts.isEmpty == false ? WidgetFeed.alertsPage : WidgetFeed.site)
    }

    private var size: WidgetSize {
        switch family {
        case .systemSmall: return .small
        case .systemMedium: return .medium
        default: return .large
        }
    }
}

struct BCWCWeatherWidget: Widget {
    var body: some WidgetConfiguration {
        StaticConfiguration(kind: "BCWCWeather", provider: BCWCProvider()) { entry in
            BCWCWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Brown County Weather")
        .description("Current conditions, forecast and NWS alerts from bcwc.cloud, for the town set in the menu bar app.")
        .supportedFamilies([.systemLarge, .systemMedium, .systemSmall])
    }
}

@main
struct BCWCWidgetBundle: WidgetBundle {
    var body: some Widget { BCWCWeatherWidget() }
}

extension WidgetData {
    // Shown only while the gallery has nothing cached yet.
    static let sample = WidgetData(
        townName: "Ripley", tempF: 34, feelsF: 26, highF: 42, lowF: 32, code: 3, isDay: true,
        tonightLowF: 24, tonightSummary: "Slight Chance Rain And Snow",
        hours: (1...6).map { .init(time: Date().addingTimeInterval(Double($0) * 3600), tempF: 34, code: 3, isDay: true, rainPct: 5) },
        days: ["Wed", "Thu", "Fri", "Sat", "Sun"].map { .init(name: $0, highF: 39, lowF: 24, summary: "Mostly Sunny", rainPct: 0) },
        alerts: [], validLabel: nil, fetchedAt: Date()
    )
}
