import Charts
import SwiftUI

enum ForecastRange: String, CaseIterable, Identifiable {
    case day = "24h", threeDays = "72h", week = "7 days"
    var id: Self { self }
}

enum ChartMetric: String, CaseIterable, Identifiable {
    case temperature = "Temperature", rain = "Rain", wind = "Wind"
    var id: Self { self }
}

private struct ForecastChartPoint: Identifiable {
    var date: Date
    var value: Double
    var series: String
    var id: String { "\(date.timeIntervalSince1970)-\(series)" }
}

struct ForecastView: View {
    @EnvironmentObject private var weather: WeatherViewModel
    @EnvironmentObject private var preferences: PreferencesStore
    @State private var range: ForecastRange = .day
    @State private var metric: ChartMetric = .temperature
    private var format: WeatherFormat { WeatherFormat(preferences: preferences.state) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 19) {
                Text("Forecast").font(.largeTitle.weight(.semibold)).accessibilityAddTraits(.isHeader)
                if let snapshot = weather.snapshot, snapshot.location.id == preferences.state.selected.id {
                    WeatherStatusBanner()
                    Picker("Forecast range", selection: $range) {
                        ForEach(ForecastRange.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    Picker("Chart metric", selection: $metric) {
                        ForEach(ChartMetric.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    chartCard(snapshot)
                    if range == .week {
                        dailyList(snapshot)
                    } else {
                        hourlyList(snapshot)
                    }
                    SourceFooter(snapshot: snapshot)
                } else {
                    WeatherUnavailable()
                }
            }
            .frame(maxWidth: 680)
            .padding(.horizontal, 20).padding(.top, 7).padding(.bottom, 24)
            .frame(maxWidth: .infinity)
        }
        .refreshable { await weather.load(for: preferences.state.selected, force: true) }
    }

    private func hours(_ snapshot: WeatherSnapshot) -> [WeatherPoint] {
        Array(snapshot.futureHours().prefix(range == .day ? 24 : 72))
    }

    private func convertedTemperature(_ value: Double) -> Double {
        preferences.state.temperatureUnit == .fahrenheit ? value * 9 / 5 + 32 : value
    }

    private func convertedWind(_ value: Double) -> Double {
        switch preferences.state.windUnit {
        case .kmh: return value
        case .mph: return value / 1.609344
        case .ms: return value / 3.6
        case .knots: return value / 1.852
        }
    }

    private func chartPoints(_ snapshot: WeatherSnapshot) -> [ForecastChartPoint] {
        if range == .week {
            return snapshot.daily.flatMap { day -> [ForecastChartPoint] in
                switch metric {
                case .temperature:
                    return [(day.high, "High"), (day.low, "Low")].compactMap { value, series in
                        value.map { ForecastChartPoint(date: day.date, value: convertedTemperature($0), series: series) }
                    }
                case .rain:
                    return day.rainProbability.map { [ForecastChartPoint(date: day.date, value: $0, series: "Rain")] } ?? []
                case .wind:
                    return day.wind.map { [ForecastChartPoint(date: day.date, value: convertedWind($0), series: "Wind")] } ?? []
                }
            }
        }
        return hours(snapshot).compactMap { point in
            let value: Double?
            switch metric {
            case .temperature: value = point.temperature.map(convertedTemperature)
            case .rain: value = point.rainProbability
            case .wind: value = point.wind.map(convertedWind)
            }
            return value.map { ForecastChartPoint(date: point.date, value: $0, series: metric.rawValue) }
        }
    }

    private func chartCard(_ snapshot: WeatherSnapshot) -> some View {
        let points = chartPoints(snapshot)
        let values = points.map(\.value)
        let minimum = values.min() ?? 0
        let maximum = values.max() ?? 1
        let lower = metric == .temperature ? floor(minimum - 2) : 0
        let upper = metric == .rain ? 100 : max(lower + 1, ceil(maximum + (metric == .temperature ? 2 : 5)))
        return VStack(alignment: .leading, spacing: 14) {
            HStack {
                Text(metric.rawValue).font(.headline)
                Spacer()
                Text(chartUnit).font(.caption.weight(.medium)).foregroundStyle(.secondary)
            }
            if points.isEmpty {
                Text("Chart data unavailable.").foregroundStyle(.secondary).frame(height: 150)
            } else {
                Chart(points) { point in
                    if range != .week || metric != .temperature {
                        AreaMark(x: .value("Time", point.date), yStart: .value("Baseline", lower),
                                 yEnd: .value(metric.rawValue, point.value))
                            .foregroundStyle(LinearGradient(colors: [WeatherStyle.blue.opacity(0.42), WeatherStyle.blue.opacity(0.02)],
                                                             startPoint: .top, endPoint: .bottom))
                    }
                    LineMark(x: .value("Time", point.date), y: .value(metric.rawValue, point.value),
                             series: .value("Series", point.series))
                        .foregroundStyle(by: .value("Series", point.series))
                        .lineStyle(StrokeStyle(lineWidth: 2.5, lineCap: .round))
                        .interpolationMethod(.linear)
                }
                .chartForegroundStyleScale { (series: String) in
                    series == "Low" ? WeatherStyle.indigo : WeatherStyle.cyan
                }
                .chartLegend(.hidden)
                .chartYScale(domain: lower...upper)
                .chartXAxis {
                    AxisMarks(values: .automatic(desiredCount: 4)) { value in
                        AxisGridLine().foregroundStyle(.secondary.opacity(0.15))
                        AxisValueLabel {
                            if let date = value.as(Date.self) {
                                Text(WeatherFormat.date(date, zone: snapshot.timeZone,
                                                        template: range == .week ? "EEE" : "j"))
                            }
                        }
                    }
                }
                .chartYAxis {
                    AxisMarks(position: .leading, values: .automatic(desiredCount: 4)) {
                        AxisGridLine().foregroundStyle(.secondary.opacity(0.16))
                        AxisValueLabel()
                    }
                }
                .frame(height: 190)
                .accessibilityLabel("\(metric.rawValue) forecast, \(range.rawValue)")
                if range == .week && metric == .temperature {
                    HStack {
                        Label("High", systemImage: "circle.fill").foregroundStyle(WeatherStyle.cyan)
                        Label("Low", systemImage: "circle.fill").foregroundStyle(WeatherStyle.indigo)
                    }
                    .font(.caption)
                }
            }
        }
        .padding(16)
        .glassSurface()
    }

    private var chartUnit: String {
        switch metric {
        case .temperature: return "°\(format.temperatureSuffix)"
        case .rain: return "%"
        case .wind: return preferences.state.windUnit.rawValue
        }
    }

    private func hourlyList(_ snapshot: WeatherSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: "Hourly details", detail: snapshot.location.name)
            LazyVStack(spacing: 0) {
                ForEach(hours(snapshot)) { point in
                    HStack(spacing: 12) {
                        Text(WeatherFormat.date(point.date, zone: snapshot.timeZone, template: "j"))
                            .font(.subheadline.weight(.medium)).frame(minWidth: 42, alignment: .leading)
                        Image(systemName: WeatherCondition.symbol(code: point.code, isDay: point.isDay ?? true))
                            .foregroundStyle(WeatherStyle.cyan).frame(width: 25)
                            .accessibilityHidden(true)
                        Text(format.temperature(point.temperature)).font(.headline.monospacedDigit())
                        Spacer(minLength: 2)
                        Label(format.percent(point.rainProbability), systemImage: "drop.fill")
                            .font(.caption).foregroundStyle(WeatherStyle.cyan)
                        Text(format.wind(point.wind)).font(.caption.monospacedDigit()).foregroundStyle(.secondary)
                    }
                    .padding(.vertical, 12)
                    .accessibilityElement(children: .combine)
                    if point.id != hours(snapshot).last?.id { Divider().opacity(0.35) }
                }
            }
            .padding(.horizontal, 15)
            .glassSurface()
        }
    }

    private func dailyList(_ snapshot: WeatherSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: "Daily details", detail: "7 days")
            ForEach(snapshot.daily) { day in
                DisclosureGroup {
                    VStack(spacing: 10) {
                        HStack {
                            Label("Rain", systemImage: "drop.fill")
                            Spacer()
                            Text(format.percent(day.rainProbability))
                        }
                        HStack {
                            Label("Max wind", systemImage: "wind")
                            Spacer()
                            Text(format.wind(day.wind))
                        }
                        if let sunrise = day.sunrise, let sunset = day.sunset {
                            HStack {
                                Label(WeatherFormat.date(sunrise, zone: snapshot.timeZone, template: "jmm"), systemImage: "sunrise")
                                Spacer()
                                Label(WeatherFormat.date(sunset, zone: snapshot.timeZone, template: "jmm"), systemImage: "sunset")
                            }
                        }
                    }
                    .font(.subheadline).foregroundStyle(.secondary).padding(.top, 12)
                } label: {
                    HStack(spacing: 12) {
                        Text(WeatherFormat.date(day.date, zone: snapshot.timeZone, template: "EEE"))
                            .font(.subheadline.weight(.semibold)).frame(width: 38, alignment: .leading)
                        Image(systemName: WeatherCondition.symbol(code: day.code))
                            .foregroundStyle(WeatherStyle.cyan).frame(width: 26)
                            .accessibilityHidden(true)
                        Spacer()
                        Text(format.temperature(day.low)).foregroundStyle(.secondary)
                        Text(format.temperature(day.high)).font(.headline)
                    }
                    .monospacedDigit()
                }
                .padding(15)
                .glassSurface(radius: 18)
            }
        }
    }
}

