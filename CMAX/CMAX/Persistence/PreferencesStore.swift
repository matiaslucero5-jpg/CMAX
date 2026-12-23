import Foundation
import SwiftUI

enum TemperatureUnit: String, Codable, CaseIterable, Identifiable {
    case celsius = "Celsius", fahrenheit = "Fahrenheit"
    var id: Self { self }
}

enum WindUnit: String, Codable, CaseIterable, Identifiable {
    case kmh = "km/h", mph = "mph", ms = "m/s", knots = "kn"
    var id: Self { self }
}

enum Appearance: String, Codable, CaseIterable, Identifiable {
    case dark = "Dark", light = "Light", system = "System"
    var id: Self { self }
    var scheme: ColorScheme? {
        switch self {
        case .dark: return .dark
        case .light: return .light
        case .system: return nil
        }
    }
}

struct NotificationPreferences: Codable, Equatable {
    var rain = false
    var temperature = false
    var wind = false
    var warnings = false
    var changes = false
    var anyEnabled: Bool { rain || temperature || wind || warnings || changes }
}

struct UserPreferences: Codable {
    var temperatureUnit: TemperatureUnit = .celsius
    var windUnit: WindUnit = .kmh
    var appearance: Appearance = .dark
    var automaticLocation = false
    var selected: WeatherLocation = .london
    var saved: [WeatherLocation] = [.london]
    var notifications = NotificationPreferences()
}

@MainActor
final class PreferencesStore: ObservableObject {
    private let key = "cmax.preferences.v1"
    private let defaults: UserDefaults

    @Published var state: UserPreferences {
        didSet {
            if let data = try? JSONEncoder().encode(state) {
                defaults.set(data, forKey: key)
            }
        }
    }

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let data = defaults.data(forKey: key),
           let state = try? JSONDecoder().decode(UserPreferences.self, from: data) {
            self.state = state
        } else {
            state = UserPreferences()
        }
    }

    func select(_ location: WeatherLocation, automatic: Bool = false) {
        var next = state
        next.selected = location
        next.automaticLocation = automatic
        if !automatic && !next.saved.contains(where: { $0.id == location.id }) {
            next.saved.append(location)
        }
        state = next
    }

    func remove(_ location: WeatherLocation) {
        var next = state
        next.saved.removeAll { $0.id == location.id }
        state = next
    }
}

