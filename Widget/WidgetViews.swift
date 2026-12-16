import AppKit
import SwiftUI

// Colours from the site (src/components/v2/v2.css): light and dark values of --page, --ink,
// --sub, --faint, --line and --blue. The alert red is the site's --v2-red.
enum Palette {
    static let page = dynamic(light: 0xFFFFFF, dark: 0x0B0B0C)
    static let ink = dynamic(light: 0x1D1D1F, dark: 0xF5F5F7)
    static let sub = dynamic(light: 0x5F5F64, dark: 0xA1A1A6)
    static let faint = dynamic(light: 0x6A6A6F, dark: 0x98989D)
    static let line = dynamic(light: 0x1D1D1F, dark: 0xFFFFFF, alpha: 0.10)
    static let blue = dynamic(light: 0x0A64C8, dark: 0x5AA9FF)
    static let sun = dynamic(light: 0xE08600, dark: 0xFFB340)
    static let alert = Color(red: 0xC0 / 255, green: 0x39 / 255, blue: 0x2B / 255)

    private static func dynamic(light: UInt32, dark: UInt32, alpha: CGFloat = 1) -> Color {
        Color(nsColor: NSColor(name: nil) { appearance in
            let hex = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(srgbRed: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255,
                           blue: CGFloat(hex & 0xFF) / 255, alpha: alpha)
        })
    }
}

enum WidgetSize { case small, medium, large }

enum Wx {
    static let labels: [Int: String] = [
        0: "Clear", 1: "Mainly clear", 2: "Partly cloudy", 3: "Overcast",
        45: "Fog", 48: "Rime fog",
        51: "Light drizzle", 53: "Drizzle", 55: "Dense drizzle", 56: "Freezing drizzle", 57: "Freezing drizzle",
        61: "Light rain", 63: "Rain", 65: "Heavy rain", 66: "Freezing rain", 67: "Freezing rain",
        71: "Light snow", 73: "Snow", 75: "Heavy snow", 77: "Snow grains",
        80: "Rain showers", 81: "Heavy showers", 82: "Violent showers",
        85: "Snow showers", 86: "Heavy snow showers",
        95: "Thunderstorm", 96: "Thunderstorm, hail", 99: "Severe storm, hail",
    ]

    static func label(_ code: Int?) -> String {
        guard let code else { return "Conditions unavailable" }
        return labels[code] ?? "Conditions"
    }

    // Same symbols as the menu bar app's Presentation.symbol.
    static func symbol(code: Int?, isDay: Bool?) -> String {
        let day = isDay ?? true
        switch code ?? -1 {
        case 0, 1: return day ? "sun.max.fill" : "moon.stars.fill"
        case 2: return day ? "cloud.sun.fill" : "cloud.moon.fill"
        case 3: return "cloud.fill"
        case 45, 48: return "cloud.fog.fill"
        case 51...57: return "cloud.drizzle.fill"
        case 61...67, 80...82: return "cloud.rain.fill"
        case 71...77, 85, 86: return "cloud.snow.fill"
        case 95...99: return "cloud.bolt.rain.fill"
        default: return "cloud.fill"
        }
    }

    // NWS short forecasts are words ("Slight Chance Rain And Snow"), so pick the symbol from them.
    static func symbol(forecast text: String) -> String {
        let t = text.lowercased()
        if t.contains("thunder") { return "cloud.bolt.rain.fill" }
        if t.contains("snow") && (t.contains("rain") || t.contains("sleet")) { return "cloud.sleet.fill" }
        if t.contains("snow") || t.contains("flurr") { return "cloud.snow.fill" }
        if t.contains("rain") || t.contains("shower") { return "cloud.rain.fill" }
        if t.contains("drizzle") { return "cloud.drizzle.fill" }
        if t.contains("fog") { return "cloud.fog.fill" }
        if t.contains("partly") || t.contains("mostly sunny") || t.contains("mostly clear") { return "cloud.sun.fill" }
        if t.contains("sunny") || t.contains("clear") { return "sun.max.fill" }
        return "cloud.fill"
    }

    static func deg(_ v: Double?) -> String {
        guard let v else { return "--" }
        return "\(Int(v.rounded()))°"
    }

    static let hourFormat: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "ha"
        f.timeZone = TimeZone(identifier: "America/New_York")
        return f
    }()

    static let clockFormat: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "h:mm a"
        f.timeZone = TimeZone(identifier: "America/New_York")
        return f
    }()

    // NWS writes "Slight Chance Rain And Snow"; the site reads in sentence case.
    static func sentence(_ text: String) -> String {
        let lower = text.lowercased()
        return lower.prefix(1).uppercased() + lower.dropFirst()
    }
}

// A weather symbol in the site's quiet style: grey clouds, amber sun, blue rain.
struct WxIcon: View {
    let name: String
    var size: CGFloat = 18

    var body: some View {
        icon.font(.system(size: size, weight: .regular)).frame(width: size * 1.25, height: size)
    }

    @ViewBuilder private var icon: some View {
        let image = Image(systemName: name)
        switch name {
        case "sun.max.fill": image.foregroundStyle(Palette.sun)
        case "cloud.sun.fill": image.symbolRenderingMode(.palette).foregroundStyle(Palette.sub, Palette.sun)
        case "cloud.rain.fill", "cloud.drizzle.fill", "cloud.bolt.rain.fill", "cloud.sleet.fill":
            image.symbolRenderingMode(.palette).foregroundStyle(Palette.sub, Palette.blue)
        default: image.symbolRenderingMode(.hierarchical).foregroundStyle(Palette.sub)
        }
    }
}

// The red alert banner: shown whenever NWS has an active alert for the county.
struct AlertStrip: View {
    let alerts: [WidgetData.Alert]

    var body: some View {
        HStack(spacing: 5) {
            Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 10, weight: .semibold))
            Text(title).font(.system(size: 11, weight: .semibold)).lineLimit(2).minimumScaleFactor(0.85)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .frame(maxWidth: .infinity, minHeight: 22, alignment: .leading)
        .background(Palette.alert, in: RoundedRectangle(cornerRadius: 7, style: .continuous))
    }

    private var title: String {
        guard let first = alerts.first else { return "" }
        return alerts.count > 1 ? "\(first.event) +\(alerts.count - 1)" : first.event
    }
}

// The large widget's alert card: event, headline and end time.
struct AlertCard: View {
    let alerts: [WidgetData.Alert]

    var body: some View {
        let first = alerts[0]
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 13, weight: .semibold)).padding(.top, 1)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(first.event).font(.system(size: 13, weight: .semibold)).lineLimit(1)
                    if alerts.count > 1 { Text("+\(alerts.count - 1) more").font(.system(size: 11, weight: .medium)).opacity(0.8) }
                }
                if let headline = first.headline {
                    Text(headline).font(.system(size: 11)).lineLimit(2).opacity(0.9)
                } else if let ends = first.endsAt {
                    Text("Until \(Wx.clockFormat.string(from: ends))").font(.system(size: 11)).opacity(0.9)
                }
            }
            Spacer(minLength: 0)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 10)
        .padding(.vertical, 8)
        .background(Palette.alert, in: RoundedRectangle(cornerRadius: 12, style: .continuous))
    }
}

struct BCWCWidgetView: View {
    let data: WidgetData?
    let stale: Bool
    let size: WidgetSize

    var body: some View {
        Group {
            if let data {
                switch size {
                case .small: SmallView(d: data)
                case .medium: MediumView(d: data)
                case .large: LargeView(d: data, stale: stale)
                }
            } else {
                VStack(alignment: .leading, spacing: 4) {
                    Text(WidgetTown.names[WidgetTown.currentID] ?? "Ripley").font(.system(size: 13, weight: .semibold))
                    Text("--°").font(.system(size: 48, weight: .regular)).tracking(-2.4)
                    Text("Weather unavailable").font(.system(size: 12)).foregroundStyle(Palette.sub)
                    Spacer(minLength: 0)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .foregroundStyle(Palette.ink)
    }
}

// Current temperature in the site's hero style: regular weight, tight tracking.
private struct BigTemp: View {
    let value: Double?
    let size: CGFloat
    var body: some View {
        Text(Wx.deg(value)).font(.system(size: size, weight: .regular)).tracking(-size * 0.05).monospacedDigit()
            .lineLimit(1).minimumScaleFactor(0.7)
    }
}

private struct NowColumn: View {
    let d: WidgetData

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline) {
                Text(d.townName).font(.system(size: 13, weight: .semibold)).tracking(-0.2).lineLimit(1)
                Spacer(minLength: 4)
                WxIcon(name: Wx.symbol(code: d.code, isDay: d.isDay), size: 17)
            }
            BigTemp(value: d.tempF, size: d.alerts.isEmpty ? 50 : 44).padding(.top, 2)
            Text(Wx.label(d.code)).font(.system(size: 13, weight: .medium)).foregroundStyle(Palette.sub).lineLimit(1)
            Text("Feels like \(Wx.deg(d.feelsF))").font(.system(size: 12)).foregroundStyle(Palette.faint).padding(.top, 1)
            Spacer(minLength: 4)
            if !d.alerts.isEmpty { AlertStrip(alerts: d.alerts) }
        }
    }
}

private struct SmallView: View {
    let d: WidgetData
    var body: some View { NowColumn(d: d) }
}

private struct HighLow: View {
    let high: Double?
    let low: Double?
    var body: some View {
        HStack(spacing: 8) {
            Text("H \(Wx.deg(high))")
            Text("L \(Wx.deg(low))").foregroundStyle(Palette.sub)
        }
        .font(.system(size: 13, weight: .medium)).monospacedDigit()
    }
}

private struct TonightLine: View {
    let d: WidgetData
    var lines = 1
    var body: some View {
        if let summary = d.tonightSummary {
            (Text("Tonight ").foregroundStyle(Palette.ink).fontWeight(.medium)
                + Text("\(Wx.deg(d.tonightLowF)) · \(Wx.sentence(summary))").foregroundStyle(Palette.sub))
                .font(.system(size: 12)).lineLimit(lines)
        }
    }
}

private struct HoursRow: View {
    let hours: [WidgetData.Hour]
    var body: some View {
        HStack(spacing: 0) {
            ForEach(hours, id: \.self) { h in
                VStack(spacing: 4) {
                    Text(Wx.hourFormat.string(from: h.time).lowercased()).font(.system(size: 11)).foregroundStyle(Palette.faint)
                    WxIcon(name: Wx.symbol(code: h.code, isDay: h.isDay), size: 15)
                    Text(Wx.deg(h.tempF)).font(.system(size: 13, weight: .medium)).monospacedDigit()
                }
                .frame(maxWidth: .infinity)
            }
        }
    }
}

private struct MediumView: View {
    let d: WidgetData
    var body: some View {
        HStack(alignment: .top, spacing: 16) {
            NowColumn(d: d).frame(width: 128)
            VStack(alignment: .leading, spacing: 4) {
                HighLow(high: d.highF, low: d.lowF)
                TonightLine(d: d, lines: 2)
                Spacer(minLength: 6)
                HoursRow(hours: Array(d.hours.prefix(5)))
            }
        }
    }
}

private struct Rule: View {
    var body: some View { Rectangle().fill(Palette.line).frame(height: 1) }
}

private struct DayRow: View {
    let day: WidgetData.Day
    var body: some View {
        HStack(spacing: 8) {
            Text(day.name).font(.system(size: 13, weight: .medium)).frame(width: 34, alignment: .leading)
            WxIcon(name: Wx.symbol(forecast: day.summary), size: 14)
            Text(Wx.sentence(day.summary)).font(.system(size: 12)).foregroundStyle(Palette.faint).lineLimit(1)
            Spacer(minLength: 6)
            Text(Wx.deg(day.lowF)).foregroundStyle(Palette.sub).frame(width: 30, alignment: .trailing)
            Text(Wx.deg(day.highF)).frame(width: 30, alignment: .trailing)
        }
        .font(.system(size: 13, weight: .medium)).monospacedDigit()
    }
}

private struct LargeView: View {
    let d: WidgetData
    let stale: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            // The site's heading: "Ripley." over "Overcast, 34°."
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 0) {
                    Text("\(d.townName).")
                    Text("\(Wx.label(d.code)), \(Wx.deg(d.tempF)).").foregroundStyle(Palette.sub)
                }
                .font(.system(size: 17, weight: .semibold)).tracking(-0.5).lineLimit(1)
                Spacer(minLength: 6)
                Text(stale ? "Not updated · \(Wx.clockFormat.string(from: d.fetchedAt))" : Wx.clockFormat.string(from: d.fetchedAt))
                    .font(.system(size: 11)).foregroundStyle(Palette.faint)
            }

            HStack(alignment: .center, spacing: 10) {
                BigTemp(value: d.tempF, size: 58)
                WxIcon(name: Wx.symbol(code: d.code, isDay: d.isDay), size: 30)
                Spacer(minLength: 6)
                VStack(alignment: .trailing, spacing: 3) {
                    Text("Feels like \(Wx.deg(d.feelsF))").font(.system(size: 13)).foregroundStyle(Palette.sub)
                    HighLow(high: d.highF, low: d.lowF)
                }
            }

            if !d.alerts.isEmpty { AlertCard(alerts: d.alerts) }

            TonightLine(d: d)
            Rule()
            HoursRow(hours: Array(d.hours.prefix(6)))
            Rule()
            VStack(spacing: 7) {
                ForEach(Array(d.days.prefix(d.alerts.isEmpty ? 5 : 3)), id: \.self) { DayRow(day: $0) }
            }
            Spacer(minLength: 0)
        }
    }
}
