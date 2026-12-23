import SwiftUI

@main
struct CMAXApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var preferences = PreferencesStore()
    @StateObject private var location = LocationService()
    @StateObject private var weather = WeatherViewModel()
    @StateObject private var network = NetworkStatus()
    @StateObject private var notifications = NotificationService()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(preferences)
                .environmentObject(location)
                .environmentObject(weather)
                .environmentObject(network)
                .environmentObject(notifications)
                .preferredColorScheme(preferences.state.appearance.scheme)
        }
    }
}

