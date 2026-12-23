import SwiftUI

struct SettingsView: View {
    @EnvironmentObject private var preferences: PreferencesStore
    @EnvironmentObject private var location: LocationService
    @EnvironmentObject private var notifications: NotificationService
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            Form {
                Section("Units") {
                    Picker("Temperature", selection: $preferences.state.temperatureUnit) {
                        ForEach(TemperatureUnit.allCases) { Text($0.rawValue).tag($0) }
                    }
                    Picker("Wind speed", selection: $preferences.state.windUnit) {
                        ForEach(WindUnit.allCases) { Text($0.rawValue).tag($0) }
                    }
                }
                Section {
                    Picker("Appearance", selection: $preferences.state.appearance) {
                        ForEach(Appearance.allCases) { Text($0.rawValue).tag($0) }
                    }
                } header: {
                    Text("Display")
                }
                Section {
                    Toggle("Automatic location", isOn: Binding(
                        get: { preferences.state.automaticLocation },
                        set: { enabled in
                            preferences.state.automaticLocation = enabled
                            if enabled { location.requestOnce() } else { location.cancel() }
                        }
                    ))
                    if let message = location.message {
                        Text(message).font(.footnote).foregroundStyle(.secondary)
                        Button("Open iOS Settings") { location.openSettings() }
                    }
                } header: {
                    Text("Location")
                } footer: {
                    Text("Automatic location requests one fix when CMAX becomes active.")
                }
                Section {
                    notificationToggle("Rain", key: \.rain)
                    notificationToggle("Temperature changes", key: \.temperature)
                    notificationToggle("Strong winds", key: \.wind)
                    notificationToggle("Official US warnings", key: \.warnings)
                    notificationToggle("Important forecast changes", key: \.changes)
                    if let message = notifications.permissionMessage {
                        Text(message).font(.footnote).foregroundStyle(.secondary)
                        Button("Open iOS Settings") { location.openSettings() }
                    }
                } header: {
                    Text("Notifications")
                } footer: {
                    Text("Forecast alerts use the selected location. Background refresh is scheduled when iOS permits. Official warnings are available for supported US locations.")
                }
                Section("Data and information") {
                    Link("Open-Meteo weather data", destination: URL(string: "https://open-meteo.com")!)
                    Link("RainViewer radar", destination: URL(string: "https://www.rainviewer.com")!)
                    Link("National Weather Service", destination: URL(string: "https://www.weather.gov")!)
                    NavigationLink("About CMAX") { AboutView() }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
    }

    private func notificationToggle(_ title: String, key: WritableKeyPath<NotificationPreferences, Bool>) -> some View {
        Toggle(title, isOn: Binding(
            get: { preferences.state.notifications[keyPath: key] },
            set: { enabled in
                if enabled {
                    Task {
                        if await notifications.requestPermission() {
                            preferences.state.notifications[keyPath: key] = true
                        }
                    }
                } else {
                    preferences.state.notifications[keyPath: key] = false
                }
            }
        ))
    }
}

struct AboutView: View {
    var body: some View {
        Form {
            Section {
                HStack(spacing: 12) {
                    BrandMark()
                    Text("CMAX").font(.title.weight(.heavy)).tracking(1.5)
                }
                Text("A native weather app for iPhone.")
                Text("Version \(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0")")
                    .foregroundStyle(.secondary)
            }
            Section("Weather data") {
                Text("Current conditions and forecasts are model data from Open-Meteo. Radar is historical precipitation imagery from RainViewer. Official US alerts are supplied by the National Weather Service.")
                Link("Open-Meteo attribution and licence", destination: URL(string: "https://open-meteo.com/en/license")!)
            }
            Section("CMAX Nowcast") {
                Text("Short-term estimates combine provider forecasts with a decaying temperature correction. Confidence is a qualitative indicator. Consult official local guidance for severe weather.")
            }
        }
        .navigationTitle("About CMAX")
        .navigationBarTitleDisplayMode(.inline)
    }
}

