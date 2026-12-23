import Foundation
import SwiftUI

@MainActor
final class WeatherViewModel: ObservableObject {
    @Published private(set) var snapshot: WeatherSnapshot?
    @Published private(set) var loading = false
    @Published private(set) var showingCache = false
    @Published private(set) var error: String?
    @Published private(set) var alerts: [OfficialAlert] = []
    @Published private(set) var alertError: String?
    @Published private(set) var revision = 0

    private let provider: any WeatherProvider
    private let cache: WeatherCache
    private let alertService: OfficialAlertService
    private var requestID = UUID()

    init(provider: any WeatherProvider = OpenMeteoProvider(),
         cache: WeatherCache = WeatherCache(),
         alertService: OfficialAlertService = OfficialAlertService()) {
        self.provider = provider
        self.cache = cache
        self.alertService = alertService
    }

    func load(for location: WeatherLocation, force: Bool = false) async {
        let id = UUID()
        requestID = id
        if snapshot?.location.id != location.id {
            snapshot = nil
            alerts = []
            alertError = nil
            showingCache = false
        }
        loading = true
        error = nil
        defer { if requestID == id { loading = false } }

        if let cached = await cache.snapshot(for: location), requestID == id, !Task.isCancelled {
            snapshot = cached
            showingCache = true
            if !force && Date.now.timeIntervalSince(cached.fetchedAt) < 600 {
                await loadAlerts(for: location, request: id)
                if requestID == id && !Task.isCancelled { revision += 1 }
                return
            }
        }
        guard requestID == id, !Task.isCancelled else { return }

        do {
            let result = try await provider.forecast(for: location)
            try Task.checkCancellation()
            guard requestID == id else { return }
            snapshot = result
            showingCache = false
            await cache.save(result)
            await loadAlerts(for: location, request: id)
            if requestID == id && !Task.isCancelled { revision += 1 }
        } catch {
            guard requestID == id, !Task.isCancelled else { return }
            self.error = error.localizedDescription
            showingCache = snapshot != nil
        }
    }

    private func loadAlerts(for location: WeatherLocation, request: UUID) async {
        guard alertService.supports(location) else {
            if requestID == request { alerts = []; alertError = nil }
            return
        }
        do {
            let result = try await alertService.alerts(for: location)
            guard requestID == request, !Task.isCancelled else { return }
            alerts = result
            alertError = nil
        } catch {
            guard requestID == request, !Task.isCancelled else { return }
            alerts = []
            alertError = "Official alerts are temporarily unavailable."
        }
    }
}

