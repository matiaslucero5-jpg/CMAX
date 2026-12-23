import SwiftUI

struct LocationPickerView: View {
    @EnvironmentObject private var preferences: PreferencesStore
    @EnvironmentObject private var location: LocationService
    @Environment(\.dismiss) private var dismiss
    @State private var query = ""
    @State private var results: [WeatherLocation] = []
    @State private var searching = false
    @State private var error: String?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    Button {
                        preferences.state.automaticLocation = true
                        location.requestOnce()
                    } label: {
                        Label("Use current location", systemImage: "location.circle.fill")
                    }
                    if location.locating { ProgressView("Finding your location") }
                    if let message = location.message {
                        Text(message).font(.footnote).foregroundStyle(.secondary)
                        Button("Open iOS Settings") { location.openSettings() }
                    }
                }
                if query.trimmingCharacters(in: .whitespacesAndNewlines).count < 2 {
                    Section("Saved locations") {
                        if preferences.state.saved.isEmpty {
                            Text("Search for a city to save it here.").foregroundStyle(.secondary)
                        }
                        ForEach(preferences.state.saved) { city in
                            row(city)
                                .contextMenu {
                                    Button("Remove saved location", role: .destructive) { preferences.remove(city) }
                                }
                        }
                        .onDelete { offsets in
                            let cities = offsets.map { preferences.state.saved[$0] }
                            for city in cities { preferences.remove(city) }
                        }
                    }
                } else {
                    Section("Search results") {
                        if searching { ProgressView("Searching") }
                        if let error { Text(error).foregroundStyle(.secondary) }
                        if !searching && error == nil && results.isEmpty {
                            Text("No matching cities found.").foregroundStyle(.secondary)
                        }
                        ForEach(results) { row($0) }
                    }
                }
            }
            .navigationTitle("Locations")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(text: $query, prompt: "Search city or place")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Done") { dismiss() } }
            }
            .task(id: query) {
                error = nil
                results = []
                let term = query.trimmingCharacters(in: .whitespacesAndNewlines)
                guard term.count >= 2 else { searching = false; return }
                searching = true
                do {
                    try await Task.sleep(for: .milliseconds(350))
                    let found = try await CitySearch().search(term)
                    try Task.checkCancellation()
                    results = found
                    searching = false
                } catch {
                    guard !Task.isCancelled else { return }
                    self.error = "City search is unavailable. Please try again."
                    searching = false
                }
            }
        }
    }

    private func row(_ city: WeatherLocation) -> some View {
        Button {
            location.cancel()
            preferences.select(city)
            dismiss()
        } label: {
            HStack {
                VStack(alignment: .leading, spacing: 3) {
                    Text(city.name).foregroundStyle(.primary)
                    Text(city.subtitle).font(.caption).foregroundStyle(.secondary)
                }
                Spacer()
                if preferences.state.selected.id == city.id {
                    Image(systemName: "checkmark").foregroundStyle(WeatherStyle.cyan)
                }
            }
        }
    }
}

