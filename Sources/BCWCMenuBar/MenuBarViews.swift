import SwiftUI

// What sits in the menu bar: one monochrome condition icon and the temperature.
struct MenuBarLabel: View {
    @ObservedObject var store: WeatherStore

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: store.symbol)
            Text(store.temperatureText).monospacedDigit()
        }
    }
}

// The panel that opens from the menu bar: a sky header, four icon tabs, and the active tab.
struct PanelView: View {
    @ObservedObject var store: WeatherStore
    @StateObject private var radar = RadarLoader()
    @ObservedObject private var updater = AppUpdater.shared
    @State private var tab: PanelTab
    @State private var openAtLogin = LoginItem.isEnabled
    // The height of the tab area. Saved across launches; the grip at the bottom changes it.
    @AppStorage("panelContentHeight") private var contentHeight: Double = 430
    @State private var dragStartHeight: Double?

    init(store: WeatherStore, tab: PanelTab = .now) {
        self.store = store
        _tab = State(initialValue: tab)
    }

    var body: some View {
        VStack(spacing: 0) {
            header
            tabBar
            Divider().opacity(0.4)
            content
                .frame(height: CGFloat(contentHeight))
            Divider().opacity(0.4)
            footer
            versionRow
            resizeGrip
        }
        .frame(width: 380)
        .background(Theme.page)
        .preferredColorScheme(.dark)
        .onChange(of: tab) { newTab in
            if newTab != .radar { radar.stop() }
            if newTab == .radar { Task { await radar.loadIfNeeded() } }
        }
        .onDisappear { radar.stop() }
        .task { if tab == .radar { await radar.loadIfNeeded() } }
    }

    // MARK: Header

    private var header: some View {
        let w = store.snapshot?.weather
        return VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 10) {
                    Text("Brown County, Ohio")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(Theme.sub)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Theme.soft, in: Capsule())
                    Menu {
                        ForEach(Towns.all) { town in
                            Button(town.name) { store.selectTown(town.id) }
                        }
                    } label: {
                        Text((w?.townName ?? Towns.name(for: store.townID)) + "  ⌄")
                            .font(.system(size: 22, weight: .bold))
                            .foregroundStyle(Theme.ink)
                    }
                    .menuStyle(.borderlessButton)
                    .fixedSize()
                }
                Spacer(minLength: 0)
                Image(systemName: store.symbol)
                    .font(.system(size: 40))
                    .symbolRenderingMode(.multicolor)
            }
            Text(store.temperatureText)
                .font(.system(size: 72, weight: .semibold))
                .tracking(-3)
                .monospacedDigit()
                .foregroundStyle(Theme.ink)
            Text(Presentation.label(w?.weatherCode))
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Theme.ink)
            Text("Feels \(Presentation.degrees(w?.apparentTemperatureF))  ·  H \(Presentation.degrees(w?.temperatureMaxF))  L \(Presentation.degrees(w?.temperatureMinF))")
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(Theme.sub)
        }
        .padding(.horizontal, 18)
        .padding(.top, 16)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    // MARK: Tabs

    private var tabBar: some View {
        HStack(spacing: 4) {
            ForEach(PanelTab.allCases) { t in
                Button {
                    withAnimation(.easeInOut(duration: 0.15)) { tab = t }
                } label: {
                    VStack(spacing: 3) {
                        Image(systemName: t.symbol)
                            .font(.system(size: 15, weight: .semibold))
                        Text(t.label)
                            .font(.system(size: 11, weight: .medium))
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 7)
                    .foregroundStyle(tab == t ? Theme.onInk : Theme.sub)
                    .background(Capsule().fill(tab == t ? Theme.ink : .clear))
                }
                .buttonStyle(.plain)
                .help(t.label)
                .accessibilityLabel(t.label)
            }
        }
        .padding(4)
        .background(Theme.cardFill, in: Capsule())
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }

    // MARK: Content

    @ViewBuilder
    private var content: some View {
        switch tab {
        case .now:
            ScrollView {
                if let snapshot = store.snapshot {
                    VStack(spacing: 10) {
                        alertCard(snapshot.alerts)
                        hourlyStrip(snapshot.weather.story?.hourly ?? [])
                        details(snapshot.weather)
                        forecastList(snapshot.forecast)
                        radarRow(snapshot.radar)
                    }
                    .padding(12)
                } else {
                    Text(store.errorMessage ?? "Loading the latest conditions…")
                        .foregroundStyle(Theme.sub)
                        .padding(16)
                }
            }
        case .radar:
            RadarTab(radar: radar)
        case .stations:
            ScrollView { StationsTab(cards: store.snapshot?.stations ?? []).padding(12) }
        case .river:
            ScrollView { RiverTab(gauges: store.snapshot?.rivers ?? []).padding(12) }
        }
    }

    private func alertCard(_ alerts: [AlertItem]) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if alerts.isEmpty {
                Label("No active NWS alerts", systemImage: "checkmark.seal.fill")
                    .foregroundStyle(Theme.ok)
                    .font(.system(size: 13, weight: .semibold))
                Text("Brown County · \(Presentation.clockText(store.snapshot?.fetchedAt.ISO8601Format()))")
                    .font(.caption).foregroundStyle(Theme.sub)
            } else {
                ForEach(alerts) { alert in
                    VStack(alignment: .leading, spacing: 2) {
                        Label(alert.event, systemImage: "exclamationmark.triangle.fill")
                            .foregroundStyle(Theme.alert)
                            .font(.system(size: 13, weight: .semibold))
                        if let headline = alert.headline { Text(headline).font(.caption) }
                        Text("Expires \(Presentation.clockText(alert.endsAt))").font(.caption).foregroundStyle(Theme.sub)
                    }
                }
            }
        }
        .glassCard()
    }

    private func hourlyStrip(_ hours: [HourPoint]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Next 6 hours").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.ink)
            HStack(spacing: 0) {
                ForEach(Array(hours.prefix(6).enumerated()), id: \.offset) { _, h in
                    VStack(spacing: 4) {
                        Text(Presentation.hourText(h.time)).font(.system(size: 10)).foregroundStyle(Theme.sub)
                        Image(systemName: Presentation.symbol(code: h.weatherCode, isDay: h.isDay))
                            .symbolRenderingMode(.multicolor)
                            .font(.system(size: 15))
                        Text(Presentation.degrees(h.temperatureF)).font(.system(size: 15, weight: .semibold)).monospacedDigit().foregroundStyle(Theme.ink)
                        Text(Presentation.number(h.precipitationProbabilityPct, "%"))
                            .font(.system(size: 10)).foregroundStyle(Theme.accent)
                    }
                    .frame(maxWidth: .infinity)
                }
            }
        }
        .glassCard()
    }

    private func details(_ w: TownWeather) -> some View {
        Grid(alignment: .leading, horizontalSpacing: 16, verticalSpacing: 10) {
            GridRow {
                stat("Humidity", Presentation.number(w.relativeHumidityPct, "%"))
                stat("Dew point", Presentation.degrees(w.dewPointF))
            }
            GridRow {
                stat("Wind", "\(Presentation.compass(w.windDirDeg)) \(Presentation.number(w.windMph)) mph")
                stat("Gusts", Presentation.number(w.windGustMph, " mph"))
            }
            GridRow {
                stat("Pressure", pressure(w.pressureMslMb))
                stat("UV", "\(Presentation.uv(w.uvIndexMax)) \(Presentation.number(w.uvIndexMax))")
            }
            GridRow {
                stat("Sunrise", Presentation.clockText(w.sunrise))
                stat("Sunset", Presentation.clockText(w.sunset))
            }
        }
        .glassCard()
    }

    private func pressure(_ mb: Double?) -> String {
        guard let mb else { return "--" }
        return String(format: "%.2f inHg", mb * 0.02953)
    }

    private func stat(_ label: String, _ value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(label).font(.system(size: 11, weight: .medium)).foregroundStyle(Theme.sub)
            Text(value).font(.system(size: 15, weight: .semibold)).monospacedDigit().foregroundStyle(Theme.ink)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func forecastList(_ periods: [ForecastPeriod]) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("NWS forecast").font(.system(size: 13, weight: .semibold)).foregroundStyle(Theme.ink)
            ForEach(Array(periods.prefix(6))) { p in
                HStack {
                    Text(p.name).font(.system(size: 12, weight: .medium)).frame(width: 88, alignment: .leading)
                    Text(p.shortForecast ?? "").font(.system(size: 12)).lineLimit(1)
                    Spacer(minLength: 4)
                    Text(Presentation.degrees(p.temperature))
                        .font(.system(size: 12, weight: .semibold)).monospacedDigit()
                }
            }
        }
        .glassCard()
    }

    private func radarRow(_ radar: RadarStatus?) -> some View {
        HStack(spacing: 6) {
            Image(systemName: "dot.radiowaves.left.and.right")
            Text(radar?.availability == "available"
                 ? "Radar · \(radar?.provider ?? "RainViewer")\(radar?.timingVerified == true ? " · frame time verified" : "")"
                 : "Radar status unavailable")
                .font(.system(size: 12))
            Spacer(minLength: 0)
        }
        .foregroundStyle(Theme.sub)
        .glassCard(padding: 10)
    }

    // MARK: Resize

    // Drag the grip to make the tab area taller or shorter. Clamped so the panel stays usable.
    private var resizeGrip: some View {
        Capsule()
            .fill(Theme.sub.opacity(0.5))
            .frame(width: 44, height: 5)
            .frame(maxWidth: .infinity)
            .padding(.vertical, 6)
            .contentShape(Rectangle())
            .help("Drag to resize")
            .gesture(
                DragGesture()
                    .onChanged { value in
                        let start = dragStartHeight ?? contentHeight
                        dragStartHeight = start
                        contentHeight = min(max(start + Double(value.translation.height), 300), 800)
                    }
                    .onEnded { _ in dragStartHeight = nil }
            )
    }

    // MARK: Version

    // Bottom line: the installed version, login-item toggle, and the update check.
    private var versionRow: some View {
        HStack(spacing: 8) {
            Text("BCWC Menu Bar \(AppUpdater.currentVersion)")
            Text("·")
            Toggle("Open at login", isOn: $openAtLogin)
                .toggleStyle(.checkbox)
                .onChange(of: openAtLogin) { on in LoginItem.set(on) }
            Spacer(minLength: 0)
            Button("Check for Updates…") { updater.checkForUpdates() }
                .buttonStyle(.borderless)
        }
        .font(.system(size: 10))
        .foregroundStyle(Theme.sub)
        .padding(.horizontal, 14)
        .padding(.bottom, 8)
    }

    // MARK: Footer

    private var footer: some View {
        HStack(spacing: 10) {
            Text(store.errorMessage ?? "Updated \(Presentation.clockText(store.snapshot?.weather.observedAt))")
                .font(.system(size: 10)).foregroundStyle(Theme.sub).lineLimit(2)
            Spacer(minLength: 0)
            Button { Task { await store.refresh() } } label: {
                Image(systemName: "arrow.clockwise")
            }
            .buttonStyle(.borderless)
            .help("Refresh now")
            .disabled(store.isRefreshing)
            Link("bcwc.cloud", destination: URL(string: "https://www.bcwc.cloud")!)
                .font(.system(size: 11))
            Button("Quit") { NSApplication.shared.terminate(nil) }
                .font(.system(size: 11))
                .buttonStyle(.borderless)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
    }
}
