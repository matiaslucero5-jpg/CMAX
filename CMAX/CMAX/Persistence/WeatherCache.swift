import Foundation

actor WeatherCache {
    private let file: URL
    private var entries: [String: WeatherSnapshot]?

    init(directory: URL? = nil) {
        let base = directory ?? FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
        file = base.appendingPathComponent("CMAX-weather-v1.json")
    }

    private func read() -> [String: WeatherSnapshot] {
        if let entries { return entries }
        let data = try? Data(contentsOf: file)
        let decoded = data.flatMap { try? JSONDecoder().decode([String: WeatherSnapshot].self, from: $0) } ?? [:]
        entries = decoded
        return decoded
    }

    func snapshot(for location: WeatherLocation, now: Date = .now) -> WeatherSnapshot? {
        guard let snapshot = read()[location.id],
              now.timeIntervalSince(snapshot.fetchedAt) < 24 * 3600 else { return nil }
        return snapshot
    }

    func save(_ snapshot: WeatherSnapshot) {
        var next = read()
        next[snapshot.location.id] = snapshot
        let recent = next.values.sorted { $0.fetchedAt > $1.fetchedAt }.prefix(12)
        next = Dictionary(uniqueKeysWithValues: recent.map { ($0.location.id, $0) })
        entries = next
        if let data = try? JSONEncoder().encode(next) {
            try? data.write(to: file, options: .atomic)
        }
    }
}

