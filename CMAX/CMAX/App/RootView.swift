import SwiftUI

enum AppSection: String, CaseIterable, Identifiable {
    case overview = "Overview", radar = "Radar", forecast = "Forecast", nowcast = "Nowcast"
    var id: Self { self }
    var symbol: String {
        switch self {
        case .overview: return "cloud.sun"
        case .radar: return "dot.radiowaves.left.and.right"
        case .forecast: return "chart.xyaxis.line"
        case .nowcast: return "clock.arrow.circlepath"
        }
    }
}

struct RootView: View {
    @EnvironmentObject private var preferences: PreferencesStore
    @EnvironmentObject private var location: LocationService
    @EnvironmentObject private var weather: WeatherViewModel
    @EnvironmentObject private var network: NetworkStatus
    @EnvironmentObject private var notifications: NotificationService
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var dynamicType
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var section: AppSection = .overview
    @State private var showLocations = false
    @State private var showSettings = false

    var body: some View {
        VStack(spacing: 0) {
            header
            Group {
                switch section {
                case .overview: DashboardView()
                case .radar: RadarView()
                case .forecast: ForecastView()
                case .nowcast: NowcastView()
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .background { WeatherBackdrop() }
        .safeAreaInset(edge: .bottom, spacing: 0) { dock }
        .sheet(isPresented: $showLocations) {
            LocationPickerView()
        }
        .sheet(isPresented: $showSettings) {
            SettingsView()
        }
        .task(id: preferences.state.selected) {
            await weather.load(for: preferences.state.selected)
        }
        .onAppear {
            if preferences.state.automaticLocation { location.requestOnce() }
        }
        .onChange(of: location.fixRevision) { _, _ in
            if let resolved = location.resolved, preferences.state.automaticLocation {
                preferences.select(resolved, automatic: true)
                showLocations = false
            }
        }
        .onChange(of: network.connected) { old, new in
            if !old && new {
                Task { await weather.load(for: preferences.state.selected, force: true) }
            }
        }
        .onChange(of: weather.revision) { _, _ in updateNotifications() }
        .onChange(of: preferences.state.notifications) { _, _ in updateNotifications() }
        .onChange(of: scenePhase) { _, phase in
            if phase == .background {
                if preferences.state.notifications.anyEnabled {
                    BackgroundWeatherRefresh.schedule()
                } else {
                    BackgroundWeatherRefresh.cancel()
                }
            }
            if phase == .active && preferences.state.automaticLocation {
                location.requestOnce()
            }
        }
    }

    private func updateNotifications() {
        let snapshot = weather.snapshot
        let alerts = weather.alerts
        let settings = preferences.state.notifications
        Task { await notifications.update(snapshot: snapshot, alerts: alerts, preferences: settings) }
    }

    private var header: some View {
        HStack(spacing: 10) {
            BrandMark()
            Text("CMAX")
                .font(.system(.title3, design: .rounded, weight: .heavy))
                .tracking(1.8)
            Spacer(minLength: 8)
            Button {
                showLocations = true
            } label: {
                HStack(spacing: 6) {
                    Image(systemName: "location.fill")
                        .font(.caption.weight(.semibold))
                    Text(preferences.state.selected.name)
                        .font(.subheadline.weight(.semibold))
                        .lineLimit(1)
                    Image(systemName: "chevron.down")
                        .font(.caption2.weight(.bold))
                }
                .padding(.horizontal, 12).padding(.vertical, 10)
                .glassSurface(radius: 18)
            }
            .accessibilityLabel("Change location, \(preferences.state.selected.name)")
            Button {
                showSettings = true
            } label: {
                Image(systemName: "slider.horizontal.3")
                    .font(.system(size: 17, weight: .semibold))
                    .frame(width: 40, height: 40)
                    .glassSurface(radius: 15)
            }
            .accessibilityLabel("Settings")
        }
        .buttonStyle(.plain)
        .padding(.horizontal, 20)
        .padding(.top, 5)
        .padding(.bottom, 12)
    }

    private var dock: some View {
        Group {
            if dynamicType.isAccessibilitySize {
                Menu {
                    ForEach(AppSection.allCases) { item in
                        Button {
                            section = item
                        } label: {
                            Label(item.rawValue, systemImage: item.symbol)
                        }
                    }
                } label: {
                    Label(section.rawValue, systemImage: section.symbol)
                        .frame(maxWidth: .infinity)
                        .padding(12)
                }
            } else {
                dockItems
            }
        }
        .padding(5)
        .glassSurface(radius: 24)
        .padding(.horizontal, 16)
        .padding(.top, 5)
        .padding(.bottom, 2)
        .background(.thinMaterial)
    }

    private var dockItems: some View {
        HStack(spacing: 4) {
            ForEach(AppSection.allCases) { item in
                Button {
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: 0.2)) { section = item }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: item.symbol)
                            .font(.system(size: 19, weight: section == item ? .semibold : .regular))
                        Text(item.rawValue).font(.caption2.weight(.semibold))
                    }
                    .foregroundStyle(section == item ? WeatherStyle.cyan : .secondary)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 9)
                    .background {
                        if section == item {
                            RoundedRectangle(cornerRadius: 16, style: .continuous)
                                .fill(WeatherStyle.blue.opacity(0.20))
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(item.rawValue)
                .accessibilityAddTraits(section == item ? [.isSelected] : [])
            }
        }
    }
}

struct WeatherUnavailable: View {
    @EnvironmentObject private var weather: WeatherViewModel
    @EnvironmentObject private var preferences: PreferencesStore
    @EnvironmentObject private var network: NetworkStatus

    var body: some View {
        if weather.loading {
            VStack(spacing: 14) {
                ProgressView().tint(WeatherStyle.cyan)
                Text("Loading weather for \(preferences.state.selected.name)")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity).padding(32)
            .glassSurface()
        } else {
            EmptyPanel(symbol: network.connected ? "cloud.slash" : "wifi.slash",
                       title: network.connected ? "Weather unavailable" : "You’re offline",
                       message: weather.error ?? "Connect to the internet to load a forecast.",
                       actionTitle: "Try again") {
                Task { await weather.load(for: preferences.state.selected, force: true) }
            }
        }
    }
}

struct WeatherStatusBanner: View {
    @EnvironmentObject private var weather: WeatherViewModel
    @EnvironmentObject private var network: NetworkStatus
    var body: some View {
        if !network.connected || weather.error != nil || weather.showingCache {
            HStack(alignment: .top, spacing: 9) {
                Image(systemName: !network.connected ? "wifi.slash" : "clock")
                    .accessibilityHidden(true)
                Text(!network.connected ? "Offline · showing saved weather" :
                     weather.error != nil ? "Refresh failed · showing saved weather" : "Showing saved weather")
                    .font(.caption.weight(.medium))
                Spacer(minLength: 0)
            }
            .foregroundStyle(WeatherStyle.amber)
            .padding(12)
            .glassSurface(radius: 15)
        }
    }
}

