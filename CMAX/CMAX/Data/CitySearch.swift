import Foundation

struct CitySearch {
    private struct Response: Decodable {
        var results: [City]?
    }
    private struct City: Decodable {
        var id: Int
        var name: String
        var latitude: Double
        var longitude: Double
        var admin1: String?
        var country: String?
    }

    func search(_ query: String) async throws -> [WeatherLocation] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else { return [] }
        var components = URLComponents(string: "https://geocoding-api.open-meteo.com/v1/search")
        components?.queryItems = [.init(name: "name", value: trimmed),
                                  .init(name: "count", value: "15"),
                                  .init(name: "language", value: "en"),
                                  .init(name: "format", value: "json")]
        guard let url = components?.url else { throw DataError.invalidURL }
        let data = try await HTTPClient.data(from: url)
        let response = try JSONDecoder().decode(Response.self, from: data)
        return (response.results ?? []).map { city in
            let region = [city.admin1, city.country].compactMap { $0 }
                .reduce(into: [String]()) { if !$0.contains($1) { $0.append($1) } }
                .joined(separator: ", ")
            return WeatherLocation(id: "city-\(city.id)", name: city.name, region: region,
                                   latitude: city.latitude, longitude: city.longitude)
        }
    }
}

