import SwiftUI
import CoreLocation

struct RadarView: View {
    @EnvironmentObject private var preferences: PreferencesStore
    @EnvironmentObject private var location: LocationService
    @StateObject private var model = RadarViewModel()
    @State private var coverage = false
    @State private var focusToken = UUID()
    @State private var focus: CLLocationCoordinate2D?
    @State private var locating = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .firstTextBaseline) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Radar").font(.largeTitle.weight(.semibold)).accessibilityAddTraits(.isHeader)
                    Text("Observed precipitation history")
                        .font(.subheadline).foregroundStyle(.secondary)
                }
                Spacer()
                Menu {
                    Toggle("Show radar coverage", isOn: $coverage)
                    Button("Refresh radar", systemImage: "arrow.clockwise") {
                        Task { await model.load(force: true) }
                    }
                } label: {
                    Image(systemName: "square.3.layers.3d")
                        .frame(width: 40, height: 40).glassSurface(radius: 14)
                }
                .accessibilityLabel("Radar layers")
            }
            ZStack(alignment: .topTrailing) {
                RadarMap(location: preferences.state.selected,
                         deviceCoordinate: location.deviceCoordinate, focusCoordinate: focus,
                         focusToken: focusToken, host: model.timeline?.host, frame: model.frame,
                         showCoverage: coverage) {
                    if model.tileError == nil {
                        Task { @MainActor in model.tileError = "Some radar tiles could not be loaded." }
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 25, style: .continuous))
                Button {
                    if let coordinate = location.deviceCoordinate {
                        focus = coordinate
                        focusToken = UUID()
                    } else {
                        locating = true
                        location.requestOnce()
                    }
                } label: {
                    Image(systemName: "location.fill")
                        .frame(width: 39, height: 39)
                        .foregroundStyle(.white)
                        .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 13))
                }
                .accessibilityLabel("Center on device location")
                .padding(12)
                if model.loading {
                    ProgressView().padding(12).background(.regularMaterial, in: Capsule())
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: 25, style: .continuous)
                    .strokeBorder(.white.opacity(0.18), lineWidth: 1).allowsHitTesting(false)
            }
            timeline
            if let error = model.error ?? model.tileError {
                Text(error).font(.caption).foregroundStyle(WeatherStyle.amber)
            }
            if locating, let message = location.message {
                Text(message).font(.caption).foregroundStyle(WeatherStyle.amber)
            }
            HStack {
                Link("Weather data by RainViewer", destination: URL(string: "https://www.rainviewer.com")!)
                Spacer()
                Text("Cloud layer unavailable").foregroundStyle(.secondary)
            }
            .font(.caption2)
        }
        .padding(.horizontal, 20).padding(.top, 7).padding(.bottom, 10)
        .frame(maxWidth: 680)
        .frame(maxWidth: .infinity)
        .task { await model.load() }
        .task(id: model.playing) {
            guard model.playing else { return }
            while !Task.isCancelled && model.playing {
                try? await Task.sleep(for: .milliseconds(700))
                if !Task.isCancelled { model.advance() }
            }
        }
        .onChange(of: location.fixRevision) { _, _ in
            if locating, let coordinate = location.deviceCoordinate {
                focus = coordinate
                focusToken = UUID()
                locating = false
            }
        }
        .onDisappear { model.playing = false }
    }

    private var timeline: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Radar timeline").font(.headline)
                    Text(model.frame.map { WeatherFormat.date($0.date, zone: .current, template: "EEE jmm") } ?? "No frames available")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button {
                    model.playing.toggle()
                } label: {
                    Image(systemName: model.playing ? "pause.fill" : "play.fill")
                        .frame(width: 39, height: 39)
                        .background(WeatherStyle.blue.opacity(0.2), in: Circle())
                }
                .accessibilityLabel(model.playing ? "Pause radar" : "Play radar")
                .disabled(model.frames.count < 2)
            }
            if model.frames.count > 1 {
                Slider(value: Binding(get: { Double(model.index) }, set: {
                    model.playing = false
                    model.index = Int($0.rounded())
                    model.tileError = nil
                }), in: 0...Double(model.frames.count - 1), step: 1)
                .tint(WeatherStyle.blue)
                .accessibilityLabel("Radar time")
                HStack {
                    Text("Earlier")
                    Spacer()
                    Text("Latest")
                }
                .font(.caption2).foregroundStyle(.secondary)
            }
        }
        .padding(15)
        .glassSurface()
    }
}

