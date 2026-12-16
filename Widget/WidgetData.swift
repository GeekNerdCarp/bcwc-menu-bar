import Foundation

// What one widget refresh shows, built from the site's public feeds (bcwc.cloud/api/...).
// Codable so the last good copy can be kept and shown when a refresh fails.
struct WidgetData: Codable {
    struct Hour: Codable, Hashable {
        var time: Date
        var tempF: Double?
        var code: Int?
        var isDay: Bool?
        var rainPct: Double?
    }

    struct Day: Codable, Hashable {
        var name: String
        var highF: Double?
        var lowF: Double?
        var summary: String
        var rainPct: Double?
    }

    struct Alert: Codable, Hashable {
        var event: String
        var headline: String?
        var endsAt: Date?
    }

    var townName: String
    var tempF: Double?
    var feelsF: Double?
    var highF: Double?
    var lowF: Double?
    var code: Int?
    var isDay: Bool
    var tonightLowF: Double?
    var tonightSummary: String?
    var hours: [Hour]
    var days: [Day]
    var alerts: [Alert]
    var validLabel: String?
    var fetchedAt: Date
}

// The menu bar app's town list and setting. The widget reads the app's "selectedTown"
// preference (read-only entitlement), and falls back to Ripley like the app does.
enum WidgetTown {
    static let names: [String: String] = [
        "aberdeen": "Aberdeen", "georgetown": "Georgetown", "mount-orab": "Mount Orab",
        "ripley": "Ripley", "russellville": "Russellville", "sardinia": "Sardinia",
    ]

    static var currentID: String {
        let saved = CFPreferencesCopyAppValue("selectedTown" as CFString, "cloud.bcwc.menubar" as CFString) as? String
        if let saved, names[saved] != nil { return saved }
        return "ripley"
    }
}

// Feed shapes. Every field is optional so a partial response still renders what it has.
private struct WeatherFeed: Decodable {
    let townName: String?
    let guidanceValidLabel: String?
    let temperatureF: Double?
    let apparentTemperatureF: Double?
    let temperatureMaxF: Double?
    let temperatureMinF: Double?
    let weatherCode: Int?
    let sunrise: String?
    let sunset: String?
    let story: StoryFeed?
}

private struct StoryFeed: Decodable { let hourly: [HourFeed]? }

private struct HourFeed: Decodable {
    let time: String?
    let temperatureF: Double?
    let precipitationProbabilityPct: Double?
    let weatherCode: Int?
    let isDay: Bool?
}

private struct PeriodsFeed: Decodable { let periods: [PeriodFeed]? }

private struct PeriodFeed: Decodable {
    let name: String
    let isDaytime: Bool
    let startTime: String?
    let temperature: Double?
    let shortForecast: String?
    let precipChancePct: Double?
}

private struct AlertsFeed: Decodable { let alerts: [AlertFeed]? }

private struct AlertFeed: Decodable {
    let event: String
    let headline: String?
    let endsAt: String?
}

enum WidgetFeed {
    static let base = URL(string: "https://www.bcwc.cloud")!
    static let site = URL(string: "https://www.bcwc.cloud/")!
    static let alertsPage = URL(string: "https://www.bcwc.cloud/?desk=alerts")!

    private static func get<T: Decodable>(_ type: T.Type, _ path: String) async throws -> T {
        var request = URLRequest(url: URL(string: path, relativeTo: base)!)
        request.timeoutInterval = 20
        request.cachePolicy = .reloadIgnoringLocalCacheData
        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(T.self, from: data)
    }

    static func load(town: String) async throws -> WidgetData {
        async let weatherCall = get(WeatherFeed.self, "/api/weather?town=\(town)&include=story")
        async let periodsCall = try? get(PeriodsFeed.self, "/api/nws-periods?town=\(town)")
        async let alertsCall = try? get(AlertsFeed.self, "/api/alerts")
        let weather = try await weatherCall
        let periods = (await periodsCall)?.periods ?? []
        let alerts = (await alertsCall)?.alerts ?? []
        let now = Date()

        // Day or night from today's sunrise and sunset, for the icon.
        var isDay = true
        if let rise = parseDate(weather.sunrise), let set = parseDate(weather.sunset) {
            isDay = now >= rise && now < set
        }

        // Next hours: the hours after the current one.
        let hours: [WidgetData.Hour] = (weather.story?.hourly ?? []).compactMap { h in
            guard let t = parseDate(h.time), t > now else { return nil }
            return .init(time: t, tempF: h.temperatureF, code: h.weatherCode, isDay: h.isDay, rainPct: h.precipitationProbabilityPct)
        }

        // Tonight, and the next days as NWS day/night pairs.
        let tonight = periods.first { !$0.isDaytime }
        var days: [WidgetData.Day] = []
        let tonightIndex = tonight.flatMap { t in periods.firstIndex { $0.name == t.name } } ?? 0
        var i = tonightIndex + 1
        while i < periods.count {
            let p = periods[i]
            if p.isDaytime {
                let night = i + 1 < periods.count && !periods[i + 1].isDaytime ? periods[i + 1] : nil
                days.append(.init(name: shortDay(p), highF: p.temperature, lowF: night?.temperature,
                                  summary: p.shortForecast ?? "", rainPct: p.precipChancePct))
                i += night == nil ? 1 : 2
            } else {
                i += 1
            }
        }

        return WidgetData(
            townName: weather.townName ?? WidgetTown.names[town] ?? "Ripley",
            tempF: weather.temperatureF,
            feelsF: weather.apparentTemperatureF,
            highF: weather.temperatureMaxF,
            lowF: weather.temperatureMinF,
            code: weather.weatherCode,
            isDay: isDay,
            tonightLowF: tonight?.temperature,
            tonightSummary: tonight?.shortForecast,
            hours: Array(hours.prefix(6)),
            days: Array(days.prefix(5)),
            alerts: alerts.map { .init(event: $0.event, headline: $0.headline, endsAt: parseDate($0.endsAt)) },
            validLabel: weather.guidanceValidLabel,
            fetchedAt: now
        )
    }

    // "Wednesday" -> "Wed"; NWS sometimes names a period "Christmas Day" and the like, kept as is if short.
    private static func shortDay(_ p: PeriodFeed) -> String {
        if let d = parseDate(p.startTime) { return dayFormatter.string(from: d) }
        return String(p.name.prefix(3))
    }

    private static let dayFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "EEE"
        f.timeZone = TimeZone(identifier: "America/New_York")
        return f
    }()

    private static let isoFractional: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()
    private static let isoPlain = ISO8601DateFormatter()

    static func parseDate(_ text: String?) -> Date? {
        guard let text else { return nil }
        return isoFractional.date(from: text) ?? isoPlain.date(from: text)
    }
}

// Keeps the last good refresh so a failed one (the weather feed sometimes returns 502)
// still shows numbers, marked as not fresh.
enum WidgetCache {
    private static let key = "lastWidgetData"

    static func save(_ data: WidgetData) {
        if let encoded = try? JSONEncoder().encode(data) { UserDefaults.standard.set(encoded, forKey: key) }
    }

    static func load() -> WidgetData? {
        guard let raw = UserDefaults.standard.data(forKey: key) else { return nil }
        return try? JSONDecoder().decode(WidgetData.self, from: raw)
    }
}
