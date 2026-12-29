import Foundation
import Darwin

struct DiscoveredMac: Identifiable, Hashable {
    let id: String
    let name: String
    let host: String
    let fairinoPort: Int
    let lerobotPort: Int
}

final class BonjourDiscovery: NSObject, ObservableObject, NetServiceBrowserDelegate, NetServiceDelegate {
    @Published var discoveredMacs: [DiscoveredMac] = []
    @Published var isSearching: Bool = false

    private let browser = NetServiceBrowser()
    private var resolvingServices: [NetService] = []
    private var onFound: ((DiscoveredMac) -> Void)?

    override init() {
        super.init()
        browser.delegate = self
    }

    func start(onFound: ((DiscoveredMac) -> Void)? = nil) {
        self.onFound = onFound
        stop()
        isSearching = true
        browser.searchForServices(ofType: "_robotcontrol._tcp.", inDomain: "local.")
    }

    func stop() {
        browser.stop()
        resolvingServices.forEach { $0.stop() }
        resolvingServices.removeAll()
        isSearching = false
    }

    // MARK: - NetServiceBrowserDelegate

    func netServiceBrowser(_ browser: NetServiceBrowser, didFind service: NetService, moreComing: Bool) {
        resolvingServices.append(service)
        service.delegate = self
        service.resolve(withTimeout: 5.0)
    }

    func netServiceBrowser(_ browser: NetServiceBrowser, didRemove service: NetService, moreComing: Bool) {
        DispatchQueue.main.async {
            self.discoveredMacs.removeAll { $0.name == service.name }
        }
    }

    func netServiceBrowser(_ browser: NetServiceBrowser, didNotSearch errorDict: [String: NSNumber]) {
        DispatchQueue.main.async {
            self.isSearching = false
        }
    }

    // MARK: - NetServiceDelegate

    func netServiceDidResolveAddress(_ sender: NetService) {
        let hostIP = Self.ipv4Address(from: sender.addresses) ?? sender.hostName?.trimmingCharacters(in: CharacterSet(charactersIn: ".")) ?? ""
        guard !hostIP.isEmpty else { return }

        var fPort = sender.port > 0 ? sender.port : 8010
        var lPort = 8000
        if let txtData = sender.txtRecordData() {
            let dict = NetService.dictionary(fromTXTRecord: txtData)
            if let fd = dict["fairino"], let s = String(data: fd, encoding: .utf8), let p = Int(s) {
                fPort = p
            }
            if let ld = dict["lerobot"], let s = String(data: ld, encoding: .utf8), let p = Int(s) {
                lPort = p
            }
        }

        let mac = DiscoveredMac(
            id: "\(sender.name)-\(hostIP)",
            name: sender.name,
            host: hostIP,
            fairinoPort: fPort,
            lerobotPort: lPort
        )

        DispatchQueue.main.async {
            if let idx = self.discoveredMacs.firstIndex(where: { $0.name == mac.name }) {
                self.discoveredMacs[idx] = mac
            } else {
                self.discoveredMacs.append(mac)
            }
            self.onFound?(mac)
        }
    }

    private static func ipv4Address(from addresses: [Data]?) -> String? {
        guard let addresses else { return nil }
        for data in addresses {
            var hostname = [CChar](repeating: 0, count: Int(NI_MAXHOST))
            let ok: Bool = data.withUnsafeBytes { ptr in
                guard let addr = ptr.baseAddress?.assumingMemoryBound(to: sockaddr.self) else { return false }
                guard addr.pointee.sa_family == sa_family_t(AF_INET) else { return false }
                return getnameinfo(addr, socklen_t(data.count), &hostname, socklen_t(hostname.count), nil, 0, NI_NUMERICHOST) == 0
            }
            if ok {
                return String(cString: hostname)
            }
        }
        return nil
    }
}
