import MapKit
import SwiftUI
import UIKit

final class RainTileOverlay: MKTileOverlay {
    let host: String
    let path: String
    let coverage: Bool
    var onFailure: (() -> Void)?

    init(host: String, path: String, coverage: Bool) {
        self.host = host
        self.path = path
        self.coverage = coverage
        super.init(urlTemplate: nil)
        tileSize = CGSize(width: 256, height: 256)
        minimumZ = 0
        maximumZ = 15
        canReplaceMapContent = false
    }

    override func loadTile(at tile: MKTileOverlayPath, result: @escaping @Sendable (Data?, Error?) -> Void) {
        let z = min(tile.z, 7)
        let difference = tile.z - z
        let x = tile.x >> difference
        let y = tile.y >> difference
        let suffix = coverage ? "0/0_0" : "2/1_1"
        guard let url = URL(string: "\(host)\(path)/256/\(z)/\(x)/\(y)/\(suffix).png") else {
            result(nil, DataError.invalidURL)
            return
        }
        Task {
            do {
                let data = try await RadarTileStore.shared.tile(url)
                guard difference > 0 else { result(data, nil); return }
                guard let image = UIImage(data: data)?.cgImage else { throw DataError.missingData }
                let scale = 1 << difference
                let width = CGFloat(image.width) / CGFloat(scale)
                let height = CGFloat(image.height) / CGFloat(scale)
                let rect = CGRect(x: CGFloat(tile.x % scale) * width, y: CGFloat(tile.y % scale) * height,
                                  width: width, height: height).integral
                guard let crop = image.cropping(to: rect),
                      let cropped = UIImage(cgImage: crop).pngData() else { throw DataError.missingData }
                result(cropped, nil)
            } catch {
                DispatchQueue.main.async { [weak self] in self?.onFailure?() }
                result(nil, error)
            }
        }
    }
}

struct RadarMap: UIViewRepresentable {
    var location: WeatherLocation
    var deviceCoordinate: CLLocationCoordinate2D?
    var focusCoordinate: CLLocationCoordinate2D?
    var focusToken: UUID
    var host: String?
    var frame: RadarFrame?
    var showCoverage: Bool
    var onTileError: () -> Void

    final class Coordinator: NSObject, MKMapViewDelegate {
        var locationID: String?
        var focusToken: UUID?
        var layerKey: String?
        var overlays: [RainTileOverlay] = []
        var selected: MKPointAnnotation?
        var device: MKPointAnnotation?

        func mapView(_ mapView: MKMapView, rendererFor overlay: MKOverlay) -> MKOverlayRenderer {
            guard let tile = overlay as? RainTileOverlay else { return MKOverlayRenderer(overlay: overlay) }
            let renderer = MKTileOverlayRenderer(tileOverlay: tile)
            renderer.alpha = tile.coverage ? 0.65 : 0.78
            return renderer
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeUIView(context: Context) -> MKMapView {
        let map = MKMapView()
        map.delegate = context.coordinator
        map.mapType = .standard
        map.overrideUserInterfaceStyle = .dark
        map.showsCompass = true
        map.showsScale = true
        return map
    }

    func updateUIView(_ map: MKMapView, context: Context) {
        let coordinator = context.coordinator
        let coordinate = CLLocationCoordinate2D(latitude: location.latitude, longitude: location.longitude)
        if coordinator.locationID != location.id {
            coordinator.locationID = location.id
            if let old = coordinator.selected { map.removeAnnotation(old) }
            let annotation = MKPointAnnotation()
            annotation.coordinate = coordinate
            annotation.title = location.name
            map.addAnnotation(annotation)
            coordinator.selected = annotation
            map.setRegion(MKCoordinateRegion(center: coordinate,
                                             span: MKCoordinateSpan(latitudeDelta: 3.5, longitudeDelta: 3.5)), animated: false)
        }
        if let deviceCoordinate {
            if let device = coordinator.device {
                device.coordinate = deviceCoordinate
            } else {
                let device = MKPointAnnotation()
                device.coordinate = deviceCoordinate
                device.title = "Device location"
                map.addAnnotation(device)
                coordinator.device = device
            }
        }
        if coordinator.focusToken != focusToken {
            coordinator.focusToken = focusToken
            if let focusCoordinate {
                map.setRegion(MKCoordinateRegion(center: focusCoordinate,
                                                 span: MKCoordinateSpan(latitudeDelta: 3.5, longitudeDelta: 3.5)), animated: true)
            }
        }
        let key = "\(host ?? "")|\(frame?.path ?? "")|\(showCoverage)"
        if key != coordinator.layerKey {
            coordinator.layerKey = key
            map.removeOverlays(coordinator.overlays)
            coordinator.overlays = []
            if let host, let frame {
                let rain = RainTileOverlay(host: host, path: frame.path, coverage: false)
                rain.onFailure = onTileError
                coordinator.overlays.append(rain)
                if showCoverage {
                    let mask = RainTileOverlay(host: host, path: "/v2/coverage/0", coverage: true)
                    mask.onFailure = onTileError
                    coordinator.overlays.append(mask)
                }
                map.addOverlays(coordinator.overlays, level: .aboveRoads)
            }
        }
    }
}

