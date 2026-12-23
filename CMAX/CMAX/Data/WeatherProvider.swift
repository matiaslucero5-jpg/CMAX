import Foundation

protocol WeatherProvider {
    var name: String { get }
    func forecast(for location: WeatherLocation) async throws -> WeatherSnapshot
}

struct OpenMeteoProvider: WeatherProvider {
    let name = "Open-Meteo"

    func forecast(for location: WeatherLocation) async throws -> WeatherSnapshot {
        var components = URLComponents(string: "https://api.open-meteo.com/v1/forecast")
        let current = "temperature_2m,relative_humidity_2m,apparent_temperature,is_day,precipitation,weather_code,cloud_cover,pressure_msl,wind_speed_10m,wind_direction_10m,wind_gusts_10m,dew_point_2m,uv_index,visibility"
        let hourly = "temperature_2m,relative_humidity_2m,apparent_temperature,precipitation_probability,precipitation,weather_code,cloud_cover,pressure_msl,wind_speed_10m,wind_direction_10m,wind_gusts_10m,dew_point_2m,uv_index,visibility,is_day"
        components?.queryItems = [
            .init(name: "latitude", value: String(location.latitude)),
            .init(name: "longitude", value: String(location.longitude)),
            .init(name: "current", value: current),
            .init(name: "hourly", value: hourly),
            .init(name: "minutely_15", value: "temperature_2m,precipitation,weather_code"),
            .init(name: "daily", value: "weather_code,temperature_2m_max,temperature_2m_min,sunrise,sunset,uv_index_max,precipitation_probability_max,wind_speed_10m_max"),
            .init(name: "timezone", value: "auto"),
            .init(name: "timeformat", value: "unixtime"),
            .init(name: "forecast_days", value: "7")
        ]
        guard let url = components?.url else { throw DataError.invalidURL }
        let data = try await HTTPClient.data(from: url)
        return try Self.decode(data, for: location)
    }

    static func decode(_ data: Data, for location: WeatherLocation, fetchedAt: Date = .now) throws -> WeatherSnapshot {
        let response = try JSONDecoder().decode(ForecastResponse.self, from: data)
        let current = response.current.point
        guard current.temperature != nil, !response.hourly.time.isEmpty else { throw DataError.missingData }
        return WeatherSnapshot(
            location: location, timeZoneID: response.timezone ?? "GMT",
            utcOffset: response.utc_offset_seconds ?? 0, fetchedAt: fetchedAt,
            current: current, hourly: response.hourly.points,
            quarterHourly: response.minutely_15?.points ?? [], daily: response.daily.days
        )
    }
}

private struct ForecastResponse: Decodable {
    var timezone: String?
    var utc_offset_seconds: Int?
    var current: CurrentDTO
    var hourly: SeriesDTO
    var minutely_15: SeriesDTO?
    var daily: DailyDTO
}

private struct CurrentDTO: Decodable {
    var time: Int64
    var temperature_2m: Double?
    var apparent_temperature: Double?
    var relative_humidity_2m: Double?
    var pressure_msl: Double?
    var wind_speed_10m: Double?
    var wind_direction_10m: Double?
    var wind_gusts_10m: Double?
    var dew_point_2m: Double?
    var uv_index: Double?
    var visibility: Double?
    var cloud_cover: Double?
    var precipitation: Double?
    var weather_code: Int?
    var is_day: Int?

    var point: WeatherPoint {
        WeatherPoint(date: Date(timeIntervalSince1970: Double(time)),
                     temperature: temperature_2m, feelsLike: apparent_temperature,
                     humidity: relative_humidity_2m, pressure: pressure_msl,
                     wind: wind_speed_10m, windDirection: wind_direction_10m,
                     gust: wind_gusts_10m, dewPoint: dew_point_2m, uv: uv_index,
                     visibility: visibility, clouds: cloud_cover, precipitation: precipitation,
                     rainProbability: nil, code: weather_code, isDay: is_day.map { $0 == 1 })
    }
}

private func value<T>(_ values: [T?]?, _ index: Int) -> T? {
    guard let values, values.indices.contains(index) else { return nil }
    return values[index]
}

private struct SeriesDTO: Decodable {
    var time: [Int64]
    var temperature_2m: [Double?]?
    var apparent_temperature: [Double?]?
    var relative_humidity_2m: [Double?]?
    var pressure_msl: [Double?]?
    var wind_speed_10m: [Double?]?
    var wind_direction_10m: [Double?]?
    var wind_gusts_10m: [Double?]?
    var dew_point_2m: [Double?]?
    var uv_index: [Double?]?
    var visibility: [Double?]?
    var cloud_cover: [Double?]?
    var precipitation: [Double?]?
    var precipitation_probability: [Double?]?
    var weather_code: [Int?]?
    var is_day: [Int?]?

    var points: [WeatherPoint] {
        time.indices.map { i in
            WeatherPoint(date: Date(timeIntervalSince1970: Double(time[i])),
                         temperature: value(temperature_2m, i), feelsLike: value(apparent_temperature, i),
                         humidity: value(relative_humidity_2m, i), pressure: value(pressure_msl, i),
                         wind: value(wind_speed_10m, i), windDirection: value(wind_direction_10m, i),
                         gust: value(wind_gusts_10m, i), dewPoint: value(dew_point_2m, i),
                         uv: value(uv_index, i), visibility: value(visibility, i),
                         clouds: value(cloud_cover, i), precipitation: value(precipitation, i),
                         rainProbability: value(precipitation_probability, i), code: value(weather_code, i),
                         isDay: value(is_day, i).map { $0 == 1 })
        }
    }
}

private struct DailyDTO: Decodable {
    var time: [Int64]
    var weather_code: [Int?]?
    var temperature_2m_max: [Double?]?
    var temperature_2m_min: [Double?]?
    var sunrise: [Int64?]?
    var sunset: [Int64?]?
    var precipitation_probability_max: [Double?]?
    var wind_speed_10m_max: [Double?]?
    var uv_index_max: [Double?]?

    var days: [WeatherDay] {
        time.indices.map { i in
            WeatherDay(date: Date(timeIntervalSince1970: Double(time[i])),
                       high: value(temperature_2m_max, i), low: value(temperature_2m_min, i),
                       code: value(weather_code, i),
                       sunrise: value(sunrise, i).map { Date(timeIntervalSince1970: Double($0)) },
                       sunset: value(sunset, i).map { Date(timeIntervalSince1970: Double($0)) },
                       rainProbability: value(precipitation_probability_max, i),
                       wind: value(wind_speed_10m_max, i), uv: value(uv_index_max, i))
        }
    }
}

