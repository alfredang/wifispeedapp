import Foundation
import Network
import Combine

/// Observes the active network path so the UI can show whether the device is on
/// Wi-Fi, cellular, or wired — and whether it's connected at all.
@MainActor
final class NetworkMonitor: ObservableObject {
    enum Connection: String {
        case wifi = "Wi-Fi"
        case cellular = "Cellular"
        case wired = "Wired"
        case other = "Other"
        case none = "Offline"

        var symbol: String {
            switch self {
            case .wifi:     return "wifi"
            case .cellular: return "antenna.radiowaves.left.and.right"
            case .wired:    return "cable.connector"
            case .other:    return "network"
            case .none:     return "wifi.slash"
            }
        }
    }

    @Published private(set) var connection: Connection = .other
    @Published private(set) var isExpensive = false

    private let monitor = NWPathMonitor()
    private let queue = DispatchQueue(label: "NetworkMonitor")

    init() {
        monitor.pathUpdateHandler = { [weak self] path in
            let conn: Connection
            if path.status != .satisfied {
                conn = .none
            } else if path.usesInterfaceType(.wifi) {
                conn = .wifi
            } else if path.usesInterfaceType(.cellular) {
                conn = .cellular
            } else if path.usesInterfaceType(.wiredEthernet) {
                conn = .wired
            } else {
                conn = .other
            }
            let expensive = path.isExpensive
            Task { @MainActor in
                self?.connection = conn
                self?.isExpensive = expensive
            }
        }
        monitor.start(queue: queue)
    }

    deinit {
        monitor.cancel()
    }
}
