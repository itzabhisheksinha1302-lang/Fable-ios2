import Foundation
import Network
import Combine

enum NetworkConnectionKind: String {
    case wifi = "Wi-Fi"
    case cellular = "Cellular"
    case wired = "Ethernet"
    case offline = "Offline"
    case unknown = "Connected"
}

protocol NetworkMonitoring: AnyObject {
    var isOnline: Bool { get }
    var connectionKind: NetworkConnectionKind { get }
    var isOnlinePublisher: AnyPublisher<Bool, Never> { get }
}

/// Monitors device network reachability via Apple's Network framework.
/// Reachability indicates local network path availability only; it does NOT
/// guarantee that the AI backend server itself is reachable.
final class NetworkMonitor: ObservableObject, NetworkMonitoring {
    @Published private(set) var isOnline: Bool = false
    @Published private(set) var connectionKind: NetworkConnectionKind = .offline

    var isOnlinePublisher: AnyPublisher<Bool, Never> {
        $isOnline.eraseToAnyPublisher()
    }

    private let monitor: NWPathMonitor
    private let queue = DispatchQueue(label: "com.fableai.network.monitor", qos: .utility)

    init() {
        self.monitor = NWPathMonitor()
        monitor.pathUpdateHandler = { [weak self] path in
            let satisfied = path.status == .satisfied
            let kind: NetworkConnectionKind
            if !satisfied {
                kind = .offline
            } else if path.usesInterfaceType(.wifi) {
                kind = .wifi
            } else if path.usesInterfaceType(.cellular) {
                kind = .cellular
            } else if path.usesInterfaceType(.wiredEthernet) {
                kind = .wired
            } else {
                kind = .unknown
            }

            DispatchQueue.main.async {
                guard let self else { return }
                if self.isOnline != satisfied {
                    self.isOnline = satisfied
                }
                if self.connectionKind != kind {
                    self.connectionKind = kind
                }
            }
        }
        monitor.start(queue: queue)
    }

    deinit {
        monitor.cancel()
    }
}
