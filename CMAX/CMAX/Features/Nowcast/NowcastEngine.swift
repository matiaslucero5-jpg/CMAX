import Foundation

enum NowcastHorizon: String, CaseIterable, Identifiable {
    case quarter = "15 min", hour = "1 h", three = "3 h", six = "6 h"
    var id: Self { self }
    var seconds: TimeInterval {
        switch self {
        case .quarter: return 900
        case .hour: return 3600
        case .three: return 10800
        case .six: return 21600
        }
    }
}

struct NowcastEstimate {
    var target: Date
    var temperature: Double?
    var providerTemperature: Double?
    var precipitationProbability: Double?
    var code: Int?
    var confidence: String
    var factors: [NowcastFactor]
}

struct NowcastFactor: Identifiable {
    var title: String
    var detail: String
    var id: String { title }
}

struct NowcastEngine {
    private let interpolation = ForecastInterpolator()
    init() {}

    func estimate(snapshot: WeatherSnapshot, horizon: NowcastHorizon, now: Date = .now) -> NowcastEstimate? {
        guard now.timeIntervalSince(snapshot.fetchedAt) < 2 * 3600,
              abs(now.timeIntervalSince(snapshot.current.date)) < 2 * 3600 else { return nil }
        let target = now.addingTimeInterval(horizon.seconds)
        let hours = snapshot.hourly
        let quarters = snapshot.quarterHourly
        let quarterTemperature = horizon == .quarter ? interpolation.sample(quarters, at: target, maxGap: 1800, value: \.temperature) : nil
        let providerTemperature = quarterTemperature ?? interpolation.sample(hours, at: target, value: \.temperature)
        let baseline = interpolation.sample(hours, at: now, value: \.temperature)
        let current = snapshot.current
        let correction: Double
        if let currentTemperature = current.temperature, let baseline {
            correction = (currentTemperature - baseline) * exp(-horizon.seconds / 3600)
        } else {
            correction = 0
        }
        let temperature = providerTemperature.map { $0 + correction }
        let rain = interpolation.sample(hours, at: target, value: \.rainProbability).map { min(100, max(0, $0)) }
        let nearest = hours.min { abs($0.date.timeIntervalSince(target)) < abs($1.date.timeIntervalSince(target)) }
        let pressure = interpolation.sample(hours, at: target, value: \.pressure)
        let wind = interpolation.sample(hours, at: target, value: \.wind)
        let clouds = interpolation.sample(hours, at: target, value: \.clouds)
        let forecastHumidity = interpolation.sample(hours, at: target, value: \.humidity)
        var factors: [NowcastFactor] = []
        var stability = 0
        var available = 0

        if let currentTemp = current.temperature, let providerTemperature {
            available += 1
            let change = providerTemperature - currentTemp
            let explanation = baseline == nil ? "A current offset is unavailable." : "CMAX reduces the current model offset over time."
            factors.append(.init(title: "Temperature trend",
                                 detail: String(format: "Provider change to this horizon is %+.1f°C. %@", change, explanation)))
        }
        if let currentPressure = current.pressure, let pressure {
            available += 1
            let change = pressure - currentPressure
            if abs(change) >= 3 { stability += 1 }
            factors.append(.init(title: "Pressure",
                                 detail: String(format: "Forecast sea-level pressure changes by %+.1f hPa.", change)))
        }
        if let currentWind = current.wind, let wind {
            available += 1
            let change = wind - currentWind
            if abs(change) >= 15 { stability += 1 }
            factors.append(.init(title: "Wind",
                                 detail: String(format: "Forecast wind speed changes by %+.1f km/h.", change)))
        }
        if let humidity = current.humidity, let clouds {
            available += 1
            if let currentClouds = current.clouds, abs(clouds - currentClouds) >= 35 { stability += 1 }
            if let forecastHumidity, abs(forecastHumidity - humidity) >= 20 { stability += 1 }
            let moisture = forecastHumidity.map {
                String(format: "Humidity changes from %.0f%% to %.0f%%.", humidity, $0)
            } ?? String(format: "Current humidity is %.0f%%.", humidity)
            factors.append(.init(title: "Moisture and cloud",
                                 detail: String(format: "%@ Forecast cloud cover is %.0f%%.", moisture, clouds)))
        }
        if let rain {
            available += 1
            if let baselineRain = interpolation.sample(hours, at: now, value: \.rainProbability),
               abs(rain - baselineRain) >= 35 { stability += 1 }
            factors.append(.init(title: "Precipitation",
                                 detail: String(format: "Hourly provider probabilities interpolate to %.0f%% at this time. The source describes the preceding hour.", rain)))
        }
        let confidence = available >= 4 && stability == 0 && horizon != .six ? "Moderate" : "Limited"
        return NowcastEstimate(target: target, temperature: temperature, providerTemperature: providerTemperature,
                               precipitationProbability: rain, code: nearest?.code, confidence: confidence, factors: factors)
    }

}

