import BackgroundTasks
import UIKit

enum BackgroundWeatherRefresh {
    static let identifier = "com.cmax.weather.refresh"

    static func register() {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: identifier, using: nil) { task in
            guard let task = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            let operation = Task { @MainActor in
                defer { schedule() }
                let store = PreferencesStore()
                let preferences = store.state
                guard preferences.notifications.anyEnabled else {
                    task.setTaskCompleted(success: true)
                    return
                }
                do {
                    let snapshot = try await OpenMeteoProvider().forecast(for: preferences.selected)
                    try Task.checkCancellation()
                    await WeatherCache().save(snapshot)
                    let alerts = (try? await OfficialAlertService().alerts(for: preferences.selected)) ?? []
                    try Task.checkCancellation()
                    await NotificationService().update(snapshot: snapshot, alerts: alerts, preferences: preferences.notifications)
                    task.setTaskCompleted(success: true)
                } catch {
                    task.setTaskCompleted(success: false)
                }
            }
            task.expirationHandler = { operation.cancel() }
        }
    }

    static func schedule() {
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: identifier)
        let request = BGAppRefreshTaskRequest(identifier: identifier)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 3600)
        try? BGTaskScheduler.shared.submit(request)
    }

    static func cancel() {
        BGTaskScheduler.shared.cancel(taskRequestWithIdentifier: identifier)
    }
}

final class AppDelegate: NSObject, UIApplicationDelegate {
    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        BackgroundWeatherRefresh.register()
        return true
    }
}

