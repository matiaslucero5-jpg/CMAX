import SwiftUI

struct DashboardView: View {
    @EnvironmentObject private var weather: WeatherViewModel
    @EnvironmentObject private var preferences: PreferencesStore

    private var format: WeatherFormat { WeatherFormat(preferences: preferences.state) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 23) {
                if let snapshot = weather.snapshot, snapshot.location.id == preferences.state.selected.id {
                    locationHeading(snapshot)
                    WeatherStatusBanner()
                    CurrentHero(snapshot: snapshot, format: format)
                    if !weather.alerts.isEmpty || weather.alertError != nil {
                        AlertPanel(alerts: weather.alerts, error: weather.alertError)
                    }
                    HourlyStrip(snapshot: snapshot, format: format)
                    conditions(snapshot)
                    if let day = today(in: snapshot) {
                        SunTimesCard(day: day, zone: snapshot.timeZone)
                    }
                    SourceFooter(snapshot: snapshot)
                } else {
                    Text("Weather overview").font(.largeTitle.weight(.semibold))
                    WeatherUnavailable()
                }
            }
            .frame(maxWidth: 680)
            .padding(.horizontal, 20)
            .padding(.top, 7)
            .padding(.bottom, 24)
            .frame(maxWidth: .infinity)
        }
        .refreshable { await weather.load(for: preferences.state.selected, force: true) }
    }

    private func locationHeading(_ snapshot: WeatherSnapshot) -> some View {
        HStack(alignment: .bottom) {
            VStack(alignment: .leading, spacing: 3) {
                Text(snapshot.location.name)
                    .font(.largeTitle.weight(.semibold))
                    .accessibilityAddTraits(.isHeader)
                TimelineView(.periodic(from: .now, by: 30)) { timeline in
                    Text(WeatherFormat.date(timeline.date, zone: snapshot.timeZone, template: "EEE MMM d jmm"))
                        .font(.subheadline).foregroundStyle(.secondary)
                }
            }
            Spacer()
            Button {
                Task { await weather.load(for: preferences.state.selected, force: true) }
            } label: {
                Group {
                    if weather.loading { ProgressView().tint(WeatherStyle.cyan) }
                    else { Image(systemName: "arrow.clockwise").font(.system(size: 16, weight: .semibold)) }
                }
                .frame(width: 40, height: 40)
                .glassSurface(radius: 15)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Refresh weather")
            .disabled(weather.loading)
        }
    }

    private func conditions(_ snapshot: WeatherSnapshot) -> some View {
        let current = snapshot.current
        let nextRain = snapshot.hourly.first { $0.date > .now }?.rainProbability
        let metrics: [WeatherMetric] = [
            .init(title: "Humidity", value: format.percent(current.humidity), symbol: "humidity.fill", color: WeatherStyle.cyan),
            .init(title: "Pressure", value: format.number(current.pressure, unit: "hPa"), symbol: "barometer", color: WeatherStyle.indigo),
            .init(title: "Wind", value: format.wind(current.wind), symbol: "wind", color: WeatherStyle.mint,
                  detail: WeatherFormat.direction(current.windDirection)),
            .init(title: "Gusts", value: format.wind(current.gust), symbol: "wind.snow", color: WeatherStyle.mint),
            .init(title: "Dew point", value: format.temperature(current.dewPoint), symbol: "drop.degreesign", color: WeatherStyle.cyan),
            .init(title: "UV index", value: format.number(current.uv, unit: "", decimals: 1), symbol: "sun.max", color: WeatherStyle.amber),
            .init(title: "Visibility", value: format.number(current.visibility.map { $0 / 1000 }, unit: "km", decimals: 1),
                  symbol: "eye", color: WeatherStyle.indigo),
            .init(title: "Cloud cover", value: format.percent(current.clouds), symbol: "cloud", color: WeatherStyle.cyan),
            .init(title: "Precipitation", value: format.percent(nextRain), symbol: "umbrella", color: WeatherStyle.blue,
                  detail: "Next hour")
        ]
        return VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: "Conditions", detail: "Provider data")
            MetricGrid(metrics: metrics)
        }
    }

    private func today(in snapshot: WeatherSnapshot) -> WeatherDay? {
        var calendar = Calendar.current
        calendar.timeZone = snapshot.timeZone
        return snapshot.daily.first { calendar.isDate($0.date, inSameDayAs: .now) }
    }
}

struct CurrentHero: View {
    @Environment(\.dynamicTypeSize) private var dynamicType
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @ScaledMetric(relativeTo: .largeTitle) private var temperatureSize: CGFloat = 79
    var snapshot: WeatherSnapshot
    var format: WeatherFormat

    private var current: WeatherPoint { snapshot.current }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                Circle().fill(WeatherStyle.mint).frame(width: 7, height: 7)
                Text("CURRENT CONDITIONS")
                    .font(.caption2.weight(.bold)).tracking(1.4)
                Spacer()
                Text("Model · \(WeatherFormat.date(current.date, zone: snapshot.timeZone, template: "jmm"))")
                    .font(.caption.weight(.medium))
            }
            if dynamicType.isAccessibilitySize {
                temperatureBlock
            } else {
                HStack(spacing: 0) {
                    temperatureBlock
                    Spacer(minLength: 0)
                    AtmosphereArt(code: current.code, isDay: current.isDay ?? true)
                        .frame(width: 116, height: 112)
                }
            }
            Rectangle().fill(.white.opacity(0.18)).frame(height: 1)
            HStack {
                Label("Feels like", systemImage: "thermometer.medium")
                    .font(.subheadline.weight(.medium))
                Spacer()
                Text(format.temperature(current.feelsLike))
                    .font(.title3.weight(.semibold).monospacedDigit())
            }
        }
        .padding(20)
        .foregroundStyle(.white)
        .background {
            WeatherAtmosphere(code: current.code, isDay: current.isDay ?? true)
                .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
        }
        .overlay {
            RoundedRectangle(cornerRadius: 28, style: .continuous)
                .strokeBorder(LinearGradient(colors: [.white.opacity(0.42), .white.opacity(0.06)],
                                             startPoint: .topLeading, endPoint: .bottomTrailing), lineWidth: 1)
                .allowsHitTesting(false)
        }
        .shadow(color: WeatherStyle.blue.opacity(0.16), radius: 18, y: 8)
    }

    private var temperatureBlock: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 2) {
                Text(format.temperature(current.temperature))
                    .font(.system(size: temperatureSize, weight: .thin, design: .rounded))
                    .monospacedDigit()
                    .contentTransition(reduceMotion ? .identity : .numericText())
                Text(format.temperatureSuffix)
                    .font(.title2.weight(.medium))
                    .foregroundStyle(.white.opacity(0.72))
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Temperature \(format.temperature(current.temperature)) \(format.temperatureSuffix)")
            Text(WeatherCondition.title(code: current.code))
                .font(.title3.weight(.semibold))
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

struct WeatherMetric: Identifiable {
    var title: String
    var value: String
    var symbol: String
    var color: Color
    var detail: String? = nil
    var id: String { title }
}

struct MetricGrid: View {
    @Environment(\.dynamicTypeSize) private var dynamicType
    var metrics: [WeatherMetric]

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 12, alignment: .top),
                                 count: dynamicType.isAccessibilitySize ? 1 : 2), spacing: 12) {
            ForEach(metrics) { metric in
                VStack(alignment: .leading, spacing: 10) {
                    HStack(spacing: 8) {
                        Image(systemName: metric.symbol)
                            .foregroundStyle(metric.color)
                            .accessibilityHidden(true)
                        Text(metric.title).font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                    }
                    Text(metric.value).font(.title2.weight(.semibold).monospacedDigit())
                        .minimumScaleFactor(0.7)
                    if let detail = metric.detail {
                        Text(detail).font(.caption.weight(.medium)).foregroundStyle(.secondary)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 92, alignment: .leading)
                .padding(15)
                .glassSurface(radius: 20)
                .accessibilityElement(children: .combine)
            }
        }
    }
}

struct HourlyStrip: View {
    var snapshot: WeatherSnapshot
    var format: WeatherFormat

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionHeading(title: "Next hours", detail: "Hourly forecast")
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 18) {
                    ForEach(Array(snapshot.futureHours().prefix(12))) { point in
                        VStack(spacing: 9) {
                            Text(WeatherFormat.date(point.date, zone: snapshot.timeZone, template: "j"))
                                .font(.caption.weight(.medium)).foregroundStyle(.secondary)
                            Image(systemName: WeatherCondition.symbol(code: point.code, isDay: point.isDay ?? true))
                                .font(.system(size: 22))
                                .foregroundStyle(WeatherStyle.cyan)
                                .frame(height: 30)
                            Text(format.temperature(point.temperature))
                                .font(.headline.monospacedDigit())
                            Text(format.percent(point.rainProbability))
                                .font(.caption2.monospacedDigit()).foregroundStyle(WeatherStyle.cyan)
                        }
                        .frame(minWidth: 46)
                        .accessibilityElement(children: .combine)
                    }
                }
                .padding(16)
            }
            .glassSurface()
        }
    }
}

struct AlertPanel: View {
    var alerts: [OfficialAlert]
    var error: String?
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Label("Official weather alerts", systemImage: "exclamationmark.triangle.fill")
                .font(.headline).foregroundStyle(WeatherStyle.amber)
            if let error { Text(error).font(.subheadline).foregroundStyle(.secondary) }
            ForEach(alerts) { alert in
                DisclosureGroup {
                    Text(alert.properties.instruction ?? alert.properties.description ?? "See the National Weather Service for details.")
                        .font(.subheadline).textSelection(.enabled)
                    if let url = URL(string: alert.id), url.scheme == "https" {
                        Link("Read official alert", destination: url).font(.caption)
                    }
                } label: {
                    Text(alert.properties.headline ?? alert.properties.event)
                        .font(.subheadline.weight(.semibold))
                }
            }
            if !alerts.isEmpty {
                Link("National Weather Service", destination: URL(string: "https://www.weather.gov")!)
                    .font(.caption)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .glassSurface()
    }
}

struct SunTimesCard: View {
    var day: WeatherDay
    var zone: TimeZone
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeading(title: "Sun times")
            if let sunrise = day.sunrise, let sunset = day.sunset, sunset > sunrise {
                TimelineView(.periodic(from: .now, by: 60)) { timeline in
                    let fraction = min(1, max(0, timeline.date.timeIntervalSince(sunrise) / sunset.timeIntervalSince(sunrise)))
                    SunArc(progress: fraction)
                        .frame(height: 67)
                        .accessibilityHidden(true)
                }
                HStack {
                    Label(WeatherFormat.date(sunrise, zone: zone, template: "jmm"), systemImage: "sunrise")
                    Spacer()
                    Label(WeatherFormat.date(sunset, zone: zone, template: "jmm"), systemImage: "sunset")
                }
                .font(.subheadline.weight(.medium))
                .foregroundStyle(WeatherStyle.amber)
            } else {
                Text("Sun times unavailable for this location and date.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .glassSurface()
    }
}

struct SunArc: View {
    var progress: Double
    var body: some View {
        GeometryReader { proxy in
            let width = max(1, proxy.size.width - 16)
            let height = max(1, proxy.size.height - 15)
            let x = 8 + width * progress
            let y = height - sin(progress * .pi) * height + 7
            ZStack(alignment: .topLeading) {
                Path { path in
                    path.move(to: CGPoint(x: 8, y: height + 7))
                    path.addQuadCurve(to: CGPoint(x: width + 8, y: height + 7),
                                      control: CGPoint(x: width / 2 + 8, y: -height + 7))
                }
                .stroke(WeatherStyle.amber.opacity(0.65), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
                Circle().fill(WeatherStyle.amber)
                    .frame(width: 12, height: 12)
                    .shadow(color: WeatherStyle.amber.opacity(0.6), radius: 6)
                    .position(x: x, y: y)
            }
        }
    }
}

struct SourceFooter: View {
    var snapshot: WeatherSnapshot? = nil
    var body: some View {
        VStack(spacing: 4) {
            HStack {
                Text("Weather data by").foregroundStyle(.secondary)
                Link("Open-Meteo", destination: URL(string: "https://open-meteo.com")!)
            }
            if let snapshot {
                Text("Retrieved \(WeatherFormat.date(snapshot.fetchedAt, zone: snapshot.timeZone, template: "MMM d jmm"))")
                    .foregroundStyle(.secondary)
            }
        }
        .font(.caption)
        .frame(maxWidth: .infinity)
    }
}

