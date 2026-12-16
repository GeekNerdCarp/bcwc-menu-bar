import SwiftUI

// Look and feel taken from bcwc.cloud's dark theme: a near-black page, grey cards with a
// hairline edge, SF numerals, white pill selection, and the site's system-colour accents.
enum Theme {
    static let page = Color(red: 0.043, green: 0.043, blue: 0.047)      // #0b0b0c
    static let cardFill = Color(red: 0.110, green: 0.110, blue: 0.118)  // #1c1c1e
    static let soft = Color(red: 0.173, green: 0.173, blue: 0.180)      // #2c2c2e
    static let ink = Color(red: 0.961, green: 0.961, blue: 0.969)       // #f5f5f7
    static let onInk = Color(red: 0.114, green: 0.114, blue: 0.118)     // #1d1d1f
    static let sub = Color(red: 0.631, green: 0.631, blue: 0.647)       // #a1a1a6
    static let accent = Color(red: 0.353, green: 0.663, blue: 1.0)      // #5aa9ff
    static let ok = Color(red: 0.188, green: 0.820, blue: 0.345)        // #30d158
    static let alert = Color(red: 1.0, green: 0.420, blue: 0.380)       // #ff6b61
    static let amber = Color(red: 1.0, green: 0.702, blue: 0.251)       // #ffb340
    static let radius: CGFloat = 18
    static let card = RoundedRectangle(cornerRadius: radius, style: .continuous)
}

extension View {
    // Card surface as on the site: a solid grey panel with a faint white hairline edge.
    func glassCard(padding: CGFloat = 12) -> some View {
        self
            .padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.cardFill, in: Theme.card)
            .overlay(Theme.card.stroke(Color.white.opacity(0.10), lineWidth: 0.5))
    }
}

enum PanelTab: CaseIterable, Identifiable {
    case now, radar, stations, river

    var id: Self { self }

    var symbol: String {
        switch self {
        case .now: return "sun.max.fill"
        case .radar: return "dot.radiowaves.left.and.right"
        case .stations: return "binoculars.fill"
        case .river: return "water.waves"
        }
    }

    var label: String {
        switch self {
        case .now: return "Now"
        case .radar: return "Radar"
        case .stations: return "Stations"
        case .river: return "River"
        }
    }
}
