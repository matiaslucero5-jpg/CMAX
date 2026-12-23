import Combine
import Foundation
import Network

@MainActor
final class NetworkStatus: ObservableObject {
    private let monitor = NWPathMonitor()
    @Published private(set) var connected = true

    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            let connected = path.status == .satisfied
            Task { @MainActor in self?.connected = connected }
        }
        monitor.start(queue: DispatchQueue(label: "cmax.network-status"))
    }

    deinit { monitor.cancel() }
}

