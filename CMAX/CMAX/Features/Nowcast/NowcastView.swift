import SwiftUI

struct NowcastView: View {
    @EnvironmentObject private var weather: WeatherViewModel
    @EnvironmentObject private var preferences: PreferencesStore
    @State private var horizon: NowcastHorizon = .quarter
    private var format: WeatherFormat { WeatherFormat(preferences: preferences.state) }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("CMAX Nowcast").font(.largeTitle.weight(.semibold)).accessibilityAddTraits(.isHeader)
                    Text("Short-term estimates and their inputs")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                if let snapshot = weather.snapshot, snapshot.location.id == preferences.state.selected.id {
                    WeatherStatusBanner()
                    Picker("Prediction horizon", selection: $horizon) {
                        ForEach(NowcastHorizon.allCases) { Text($0.rawValue).tag($0) }
                    }
                    .pickerStyle(.segmented)
                    TimelineView(.periodic(from: .now, by: 60)) { timeline in
                        if let estimate = NowcastEngine().estimate(snapshot: snapshot, horizon: horizon, now: timeline.date) {
                            estimatePanel(estimate, zone: snapshot.timeZone)
                        } else {
                            EmptyPanel(symbol: "clock.badge.exclamationmark", title: "Estimate unavailable",
                                       message: "Refresh weather to use recent provider data.", actionTitle: "Refresh") {
                                Task { await weather.load(for: preferences.state.selected, force: true) }
                            }
                        }
                    }
                    Text("CMAX blends the provider temperature with a decaying correction from its current conditions. Rain probability and condition codes come from the provider. Confidence considers input availability and changes in pressure, wind, humidity, cloud cover, and precipitation probability.")
                        .font(.subheadline).foregroundStyle(.secondary)
                    Text("These estimates are not severe-weather warnings. Follow official local guidance for dangerous weather.")
                        .font(.footnote.weight(.medium)).foregroundStyle(WeatherStyle.amber)
                    SourceFooter(snapshot: snapshot)
                } else {
                    WeatherUnavailable()
                }
            }
            .frame(maxWidth: 680)
            .padding(.horizontal, 20).padding(.top, 7).padding(.bottom, 24)
            .frame(maxWidth: .infinity)
        }
    }

    private func estimatePanel(_ estimate: NowcastEstimate, zone: TimeZone) -> some View {
        VStack(alignment: .leading, spacing: 18) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("CMAX estimate").font(.headline)
                    Spacer()
                    Text(estimate.confidence + " confidence")
                        .font(.caption.weight(.semibold))
                        .padding(8)
                        .background(WeatherStyle.blue.opacity(0.18), in: Capsule())
                }
                Text(WeatherFormat.date(estimate.target, zone: zone, template: "EEE jmm"))
                    .font(.caption).foregroundStyle(.secondary)
                HStack(alignment: .firstTextBaseline) {
                    Text(format.temperature(estimate.temperature))
                        .font(.system(.largeTitle, design: .rounded, weight: .light))
                    Text(WeatherCondition.title(code: estimate.code))
                        .font(.subheadline.weight(.medium)).foregroundStyle(.secondary)
                }
                Label("Precipitation \(format.percent(estimate.precipitationProbability))", systemImage: "drop.fill")
                    .font(.subheadline).foregroundStyle(WeatherStyle.cyan)
                Text("Provider temperature \(format.temperature(estimate.providerTemperature))")
                    .font(.caption).foregroundStyle(.secondary)
            }
            Divider()
            SectionHeading(title: "Why this estimate?")
            if estimate.factors.isEmpty {
                Text("The provider did not supply enough inputs to explain this estimate.")
                    .font(.subheadline).foregroundStyle(.secondary)
            }
            ForEach(estimate.factors) { factor in
                VStack(alignment: .leading, spacing: 3) {
                    Text(factor.title).font(.subheadline.weight(.semibold))
                    Text(factor.detail).font(.footnote).foregroundStyle(.secondary)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(18)
        .glassSurface()
    }
}

