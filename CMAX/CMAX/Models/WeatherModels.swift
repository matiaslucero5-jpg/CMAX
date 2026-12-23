import Foundation

struct WeatherLocation: Codable, Identifiable, Hashable {
    var id: String
    var name: String
    var region: String
    var latitude: Double
    var longitude: Double

    static let london = WeatherLocation(
        id: "default-london", name: "London", region: "United Kingdom",
        latitude: 51.5074, longitude: -0.1278
    )

    var subtitle: String { region.isEmpty ? "Selected location" : region }
}

struct WeatherPoint: Codable, Identifiable, Equatable {
    var date: Date
    var temperature: Double?
    var feelsLike: Double?
    var humidity: Double?
    var pressure: Double?
    var wind: Double?
    var windDirection: Double?
    var gust: Double?
    var dewPoint: Double?
    var uv: Double?
    var visibility: Double?
    var clouds: Double?
    var precipitation: Double?
    var rainProbability: Double?
    var code: Int?
    var isDay: Bool?

    var id: Date { date }
}

struct WeatherDay: Codable, Identifiable {
    var date: Date
    var high: Double?
    var low: Double?
    var code: Int?
    var sunrise: Date?
    var sunset: Date?
    var rainProbability: Double?
    var wind: Double?
    var uv: Double?

    var id: Date { date }
}

struct WeatherSnapshot: Codable {
    var location: WeatherLocation
    var timeZoneID: String
    var utcOffset: Int
    var fetchedAt: Date
    var current: WeatherPoint
    var hourly: [WeatherPoint]
    var quarterHourly: [WeatherPoint]
    var daily: [WeatherDay]

    var timeZone: TimeZone {
        TimeZone(identifier: timeZoneID) ?? TimeZone(secondsFromGMT: utcOffset) ?? .gmt
    }

    func futureHours(from date: Date = .now) -> [WeatherPoint] {
        let start = date.addingTimeInterval(-3600)
        return hourly.filter { $0.date > start }
    }
}

enum WeatherCondition {
    static func title(code: Int?) -> String {
        guard let code else { return "Unavailable" }
        switch code {
        case 0: return "Clear sky"
        case 1: return "Mostly clear"
        case 2: return "Partly cloudy"
        case 3: return "Overcast"
        case 45, 48: return "Fog"
        case 51, 53, 55: return "Drizzle"
        case 56, 57: return "Freezing drizzle"
        case 61, 63, 65: return "Rain"
        case 66, 67: return "Freezing rain"
        case 71, 73, 75, 77: return "Snow"
        case 80, 81, 82: return "Rain showers"
        case 85, 86: return "Snow showers"
        case 95, 96, 97, 99: return "Thunderstorm"
        default: return "Unknown conditions"
        }
    }

    static func symbol(code: Int?, isDay: Bool = true) -> String {
        guard let code else { return "questionmark.circle" }
        switch code {
        case 0, 1: return isDay ? "sun.max.fill" : "moon.stars.fill"
        case 2: return isDay ? "cloud.sun.fill" : "cloud.moon.fill"
        case 3: return "cloud.fill"
        case 45, 48: return "cloud.fog.fill"
        case 51, 53, 55, 56, 57: return "cloud.drizzle.fill"
        case 61, 63, 65, 66, 67, 80, 81, 82: return "cloud.rain.fill"
        case 71, 73, 75, 77, 85, 86: return "cloud.snow.fill"
        case 95, 96, 97, 99: return "cloud.bolt.rain.fill"
        default: return "cloud"
        }
    }

    static func isPrecipitation(_ code: Int?) -> Bool {
        guard let code else { return false }
        return code >= 51
    }

    static func isRain(_ code: Int?) -> Bool {
        guard let code else { return false }
        return (51...67).contains(code) || (80...82).contains(code)
    }
}

extension Array {
    func element(at index: Int) -> Element? {
        guard indices.contains(index) else { return nil }
        return self[index]
    }
}

