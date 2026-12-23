import Foundation

struct OfficialAlert: Decodable, Identifiable {
    var id: String
    var properties: Properties

    struct Properties: Decodable {
        var event: String
        var headline: String?
        var description: String?
        var instruction: String?
        var severity: String?
    }
}

struct OfficialAlertService {
    private struct Collection: Decodable {
        var features: [OfficialAlert]
    }

    func supports(_ location: WeatherLocation) -> Bool {
        location.region.contains("United States") || location.region.contains("Puerto Rico") ||
        location.region.contains("Guam") || location.region.contains("Virgin Islands")
    }

    func alerts(for location: WeatherLocation) async throws -> [OfficialAlert] {
        guard supports(location) else { return [] }
        var components = URLComponents(string: "https://api.weather.gov/alerts/active")
        components?.queryItems = [.init(name: "point", value: "\(location.latitude),\(location.longitude)")]
        guard let url = components?.url else { throw DataError.invalidURL }
        let data = try await HTTPClient.data(from: url, headers: [
            "Accept": "application/geo+json",
            "User-Agent": "CMAX-iOS/1.0"
        ])
        return try JSONDecoder().decode(Collection.self, from: data).features
    }
}

