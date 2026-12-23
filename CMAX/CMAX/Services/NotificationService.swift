import Combine
import Foundation
import UserNotifications

@MainActor
final class NotificationService: ObservableObject {
    @Published private(set) var permissionMessage: String?
    private let center = UNUserNotificationCenter.current()
    private let identifiers = ["cmax.rain", "cmax.temperature", "cmax.wind", "cmax.warnings", "cmax.changes"]

    func requestPermission() async -> Bool {
        do {
            let allowed = try await center.requestAuthorization(options: [.alert, .sound, .badge])
            permissionMessage = allowed ? nil : "Notifications are off. You can enable them in iOS Settings."
            return allowed
        } catch {
            permissionMessage = "Notification permission could not be requested."
            return false
        }
    }

    func update(snapshot: WeatherSnapshot?, alerts: [OfficialAlert], preferences: NotificationPreferences) async {
        center.removePendingNotificationRequests(withIdentifiers: identifiers)
        guard preferences.anyEnabled, let snapshot,
              Date.now.timeIntervalSince(snapshot.fetchedAt) < 2 * 3600 else { return }
        let settings = await center.notificationSettings()
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }

        let now = Date.now
        let hours = snapshot.hourly.filter { $0.date > now.addingTimeInterval(3600) && $0.date <= now.addingTimeInterval(6 * 3600) }
        if preferences.rain, let hour = hours.first(where: {
            ($0.rainProbability ?? -1) >= 60 && WeatherCondition.isRain($0.code)
        }),
           let chance = hour.rainProbability {
            await schedule("cmax.rain", title: "Rain in the forecast",
                           body: "\(snapshot.location.name) has a \(Int(chance.rounded()))% chance of precipitation in the upcoming hour.",
                           at: hour.date.addingTimeInterval(-3600))
        }
        if preferences.temperature, let current = snapshot.current.temperature,
           let hour = hours.first(where: { abs(($0.temperature ?? current) - current) >= 5 }),
           let temperature = hour.temperature {
            await schedule("cmax.temperature", title: "Temperature change",
                           body: "The forecast for \(snapshot.location.name) reaches \(Int(temperature.rounded()))°C.",
                           at: hour.date)
        }
        if preferences.wind, let hour = hours.first(where: { ($0.wind ?? 0) >= 50 || ($0.gust ?? 0) >= 65 }) {
            await schedule("cmax.wind", title: "Strong winds in the forecast",
                           body: "Strong winds or gusts are forecast near \(snapshot.location.name).",
                           at: hour.date.addingTimeInterval(-3600))
        }

        let defaults = UserDefaults.standard
        if preferences.warnings {
            let seenKey = "cmax.seenWarnings"
            let seen = defaults.stringArray(forKey: seenKey) ?? []
            if let alert = alerts.first(where: {
                $0.properties.event.localizedCaseInsensitiveContains("warning") && !seen.contains($0.id)
            }) {
                let scheduled = await schedule("cmax.warnings", title: alert.properties.event,
                                               body: alert.properties.headline ?? "An official weather warning is active for \(snapshot.location.name).",
                                               at: nil)
                if scheduled { defaults.set(Array((seen + [alert.id]).suffix(100)), forKey: seenKey) }
            }
        }
        if preferences.changes, let temperature = snapshot.current.temperature {
            let key = "cmax.forecastSignature.\(snapshot.location.id)"
            let next = hours.first
            let signature = [temperature, next?.rainProbability ?? -1, next?.wind ?? -1]
            if let old = defaults.array(forKey: key) as? [Double], old.count == 3,
               abs(old[0] - signature[0]) >= 4 || (old[1] >= 0 && signature[1] >= 0 && abs(old[1] - signature[1]) >= 35) ||
               (old[2] >= 0 && signature[2] >= 0 && abs(old[2] - signature[2]) >= 25) {
                await schedule("cmax.changes", title: "Forecast updated",
                               body: "The latest forecast for \(snapshot.location.name) has changed significantly.", at: nil)
            }
            defaults.set(signature, forKey: key)
        }
    }

    @discardableResult
    private func schedule(_ id: String, title: String, body: String, at date: Date?) async -> Bool {
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default
        let trigger = date.map { UNTimeIntervalNotificationTrigger(timeInterval: max(60, $0.timeIntervalSinceNow), repeats: false) }
        do {
            try await center.add(UNNotificationRequest(identifier: id, content: content, trigger: trigger))
            return true
        } catch {
            return false
        }
    }
}

