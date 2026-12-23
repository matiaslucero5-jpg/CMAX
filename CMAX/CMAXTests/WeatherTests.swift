import XCTest
@testable import CMAX

final class WeatherTests: XCTestCase {
    func testProviderDecodingPreservesMissingValuesAndDates() throws {
        // Synthetic fixture for decoding tests only.
        let json = """
        {
          "timezone": "Europe/London", "utc_offset_seconds": 0,
          "current": {
            "time": 1735689600, "temperature_2m": 7.5,
            "relative_humidity_2m": 83, "weather_code": 2, "is_day": 0
          },
          "hourly": {
            "time": [1735689600, 1735693200],
            "temperature_2m": [7.5, null], "precipitation_probability": [20, 65],
            "weather_code": [2, 61]
          },
          "minutely_15": {
            "time": [1735689600], "temperature_2m": [7.5], "weather_code": [2]
          },
          "daily": {
            "time": [1735689600], "temperature_2m_max": [9],
            "temperature_2m_min": [3], "sunrise": [1735718400],
            "sunset": [1735747200], "weather_code": [2]
          }
        }
        """
        let fetched = Date(timeIntervalSince1970: 1735689700)
        let snapshot = try OpenMeteoProvider.decode(Data(json.utf8), for: .london, fetchedAt: fetched)
        XCTAssertEqual(snapshot.current.temperature, 7.5)
        XCTAssertEqual(snapshot.current.isDay, false)
        XCTAssertNil(snapshot.current.pressure)
        XCTAssertEqual(snapshot.hourly.count, 2)
        XCTAssertNil(snapshot.hourly[1].temperature)
        XCTAssertEqual(snapshot.hourly[1].rainProbability, 65)
        XCTAssertEqual(snapshot.daily.first?.high, 9)
        XCTAssertEqual(snapshot.quarterHourly.count, 1)
        XCTAssertEqual(snapshot.fetchedAt, fetched)
        XCTAssertEqual(snapshot.timeZone.identifier, "Europe/London")
    }

    func testUnitsAndCompass() {
        var preferences = UserPreferences()
        preferences.temperatureUnit = .fahrenheit
        preferences.windUnit = .mph
        let format = WeatherFormat(preferences: preferences)
        XCTAssertEqual(format.temperature(0), "32°")
        XCTAssertEqual(format.wind(16.09344), "10 mph")
        XCTAssertEqual(format.temperature(nil), "—")
        XCTAssertEqual(WeatherFormat.direction(0), "N")
        XCTAssertEqual(WeatherFormat.direction(359), "N")
        XCTAssertEqual(WeatherFormat.direction(225), "SW")
    }

    func testInterpolationDoesNotBridgeLongGapsOrExtrapolate() {
        let start = Date(timeIntervalSince1970: 1_735_689_600)
        let points = [
            WeatherPoint(date: start, temperature: 10),
            WeatherPoint(date: start.addingTimeInterval(3600), temperature: 14)
        ]
        let interpolation = ForecastInterpolator()
        XCTAssertEqual(interpolation.sample(points, at: start.addingTimeInterval(1800), value: \.temperature), 12)
        XCTAssertNil(interpolation.sample(points, at: start.addingTimeInterval(1800), maxGap: 900, value: \.temperature))
        XCTAssertNil(interpolation.sample(points, at: start.addingTimeInterval(-1), value: \.temperature))
    }

    func testNowcastBlendsCurrentOffsetAndExplainsInputs() throws {
        let now = Date(timeIntervalSince1970: 1_735_689_600)
        let current = WeatherPoint(date: now, temperature: 12, humidity: 80, pressure: 1010,
                                   wind: 10, clouds: 45, code: 2)
        let hours = (0...7).map { hour in
            WeatherPoint(date: now.addingTimeInterval(Double(hour) * 3600),
                         temperature: 10 + Double(hour), humidity: 80, pressure: 1010,
                         wind: 10, clouds: 45, rainProbability: 30, code: 2)
        }
        let snapshot = WeatherSnapshot(location: .london, timeZoneID: "GMT", utcOffset: 0,
                                       fetchedAt: now, current: current, hourly: hours,
                                       quarterHourly: [], daily: [])
        let estimate = try XCTUnwrap(NowcastEngine().estimate(snapshot: snapshot, horizon: .hour, now: now))
        XCTAssertEqual(try XCTUnwrap(estimate.temperature), 11 + 2 * exp(-1), accuracy: 0.001)
        XCTAssertEqual(estimate.precipitationProbability, 30)
        XCTAssertEqual(estimate.confidence, "Moderate")
        XCTAssertEqual(estimate.factors.count, 5)
        XCTAssertNil(NowcastEngine().estimate(snapshot: snapshot, horizon: .six, now: now.addingTimeInterval(8000)))
    }

    func testCacheExpiresAndSeparatesLocations() async throws {
        let directory = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        let cache = WeatherCache(directory: directory)
        let now = Date.now
        let current = WeatherPoint(date: now, temperature: 10)
        let snapshot = WeatherSnapshot(location: .london, timeZoneID: "GMT", utcOffset: 0,
                                       fetchedAt: now, current: current, hourly: [],
                                       quarterHourly: [], daily: [])
        await cache.save(snapshot)
        let restored = await WeatherCache(directory: directory).snapshot(for: .london, now: now)
        let expired = await cache.snapshot(for: .london, now: now.addingTimeInterval(86401))
        let other = WeatherLocation(id: "other", name: "Other", region: "", latitude: 0, longitude: 0)
        let missing = await cache.snapshot(for: other, now: now)
        XCTAssertEqual(restored?.current.temperature, 10)
        XCTAssertNil(expired)
        XCTAssertNil(missing)
    }
}

