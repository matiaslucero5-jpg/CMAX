import Combine
import Foundation
import UIKit

struct RadarFrame: Codable, Hashable, Identifiable {
    var time: Int
    var path: String
    var id: Int { time }
    var date: Date { Date(timeIntervalSince1970: Double(time)) }
}

struct RadarTimeline: Decodable {
    var host: String
    var radar: RadarFrames

    struct RadarFrames: Decodable {
        var past: [RadarFrame]
    }
}

actor RadarProvider {
    static let shared = RadarProvider()
    private var cached: (date: Date, timeline: RadarTimeline)?

    func timeline(force: Bool = false) async throws -> RadarTimeline {
        if !force, let cached, Date.now.timeIntervalSince(cached.date) < 300 {
            return cached.timeline
        }
        let url = URL(string: "https://api.rainviewer.com/public/weather-maps.json")!
        let data = try await HTTPClient.data(from: url)
        let timeline = try JSONDecoder().decode(RadarTimeline.self, from: data)
        guard !timeline.radar.past.isEmpty else { throw DataError.missingData }
        cached = (.now, timeline)
        return timeline
    }
}

actor RadarTileStore {
    static let shared = RadarTileStore()
    private var cache: [URL: Data] = [:]
    private var order: [URL] = []
    private var requests: [URL: Task<Data, Error>] = [:]
    private var recentRequests: [Date] = []

    private func reserveRequest() async throws {
        while true {
            try Task.checkCancellation()
            let now = Date.now
            recentRequests.removeAll { now.timeIntervalSince($0) >= 60 }
            if recentRequests.count < 80 {
                recentRequests.append(now)
                return
            }
            let delay = max(0.1, 60 - now.timeIntervalSince(recentRequests[0]))
            try await Task.sleep(for: .seconds(delay))
        }
    }

    func tile(_ url: URL) async throws -> Data {
        if let data = cache[url] { return data }
        if let request = requests[url] { return try await request.value }
        let request = Task {
            try await self.reserveRequest()
            return try await HTTPClient.data(from: url)
        }
        requests[url] = request
        do {
            let data = try await request.value
            requests[url] = nil
            cache[url] = data
            order.append(url)
            if order.count > 240 {
                cache[order.removeFirst()] = nil
            }
            return data
        } catch {
            requests[url] = nil
            throw error
        }
    }
}

@MainActor
final class RadarViewModel: ObservableObject {
    @Published private(set) var timeline: RadarTimeline?
    @Published var index = 0
    @Published var playing = false
    @Published private(set) var loading = false
    @Published private(set) var error: String?
    @Published var tileError: String?

    var frames: [RadarFrame] { timeline?.radar.past.sorted { $0.time < $1.time } ?? [] }
    var frame: RadarFrame? { frames.element(at: index) }

    func load(force: Bool = false) async {
        loading = true
        error = nil
        defer { loading = false }
        do {
            let result = try await RadarProvider.shared.timeline(force: force)
            try Task.checkCancellation()
            timeline = result
            index = max(0, frames.count - 1)
            tileError = nil
        } catch {
            guard !Task.isCancelled else { return }
            self.error = "Radar history is unavailable. \(error.localizedDescription)"
            playing = false
        }
    }

    func advance() {
        guard !frames.isEmpty else { return }
        tileError = nil
        index = (index + 1) % frames.count
    }
}

