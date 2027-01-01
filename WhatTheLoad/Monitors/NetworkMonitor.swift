import Foundation
import SystemConfiguration

@Observable
class NetworkMonitor {
    var current: NetworkMetrics?
    var download = SampleHistory()
    var upload = SampleHistory()

    private var timer: Timer?
    @ObservationIgnored private var previousCounters: [String: (received: UInt32, sent: UInt32)] = [:]
    @ObservationIgnored private var previousSampleAt: Date?
    @ObservationIgnored private var connectionNames: [String: String] = [:]
    private let store = SCDynamicStoreCreate(nil, "WhatTheLoad.NetworkMonitor" as CFString, nil, nil)
    private var cachedActiveConnections = 0
    private var lastConnectionCountRefresh = Date.distantPast
    private var isRefreshingConnections = false
    private let connectionQueue = DispatchQueue(label: "WhatTheLoad.NetworkMonitor.Connections", qos: .utility)

    func start(interval: TimeInterval = 1.0) {
        timer?.invalidate()
        previousCounters = [:]
        previousSampleAt = nil
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            self?.update()
        }
        update()
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func update() {
        let now = Date()
        let interfaces = readInterfaces()
        var received: UInt64 = 0
        var sent: UInt64 = 0
        for (name, counters) in interfaces.counters {
            guard let before = previousCounters[name] else { continue }
            received += Self.counterDelta(current: counters.received, previous: before.received)
            sent += Self.counterDelta(current: counters.sent, previous: before.sent)
        }
        let elapsed = previousSampleAt.map { max(now.timeIntervalSince($0), 0.001) }
        previousCounters = interfaces.counters
        previousSampleAt = now

        let primary = primaryInterface()
        let metrics = NetworkMetrics(
            timestamp: now,
            uploadSpeed: elapsed.map { Double(sent) / $0 } ?? 0,
            downloadSpeed: elapsed.map { Double(received) / $0 } ?? 0,
            connectionName: primary.map(connectionName),
            interfaceName: primary,
            localIP: primary.flatMap { interfaces.addresses[$0] },
            activeConnections: getActiveConnections()
        )
        current = metrics
        if elapsed != nil {
            download.add(metrics.downloadSpeed, at: now)
            upload.add(metrics.uploadSpeed, at: now)
        }
    }

    /// The counters are 32 bits wide and start again after 4 GB. A difference of
    /// more than half of that is a reset, such as after reconnecting.
    static func counterDelta(current: UInt32, previous: UInt32) -> UInt64 {
        let delta = current &- previous
        return delta > UInt32.max / 2 ? 0 : UInt64(delta)
    }

    private func primaryInterface() -> String? {
        guard let store, let state = SCDynamicStoreCopyValue(store, "State:/Network/Global/IPv4" as CFString) as? [String: Any] else { return nil }
        return state["PrimaryInterface"] as? String
    }

    private func connectionName(for interface: String) -> String {
        if let known = connectionNames[interface] { return known }
        for candidate in SCNetworkInterfaceCopyAll() as? [SCNetworkInterface] ?? [] {
            guard let name = SCNetworkInterfaceGetBSDName(candidate) as String? else { continue }
            connectionNames[name] = SCNetworkInterfaceGetLocalizedDisplayName(candidate) as String?
        }
        let name = connectionNames[interface] ?? (interface.hasPrefix("utun") ? "VPN" : interface)
        connectionNames[interface] = name
        return name
    }

    private func readInterfaces() -> (counters: [String: (received: UInt32, sent: UInt32)], addresses: [String: String]) {
        var counters: [String: (received: UInt32, sent: UInt32)] = [:]
        var addresses: [String: String] = [:]
        var first: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&first) == 0 else { return (counters, addresses) }
        defer { freeifaddrs(first) }

        var next = first
        while let entry = next?.pointee {
            next = entry.ifa_next
            guard let address = entry.ifa_addr else { continue }
            let name = String(cString: entry.ifa_name)
            switch Int32(address.pointee.sa_family) {
            case AF_LINK where name.hasPrefix("en"):
                if let data = entry.ifa_data?.assumingMemoryBound(to: if_data.self).pointee {
                    counters[name] = (data.ifi_ibytes, data.ifi_obytes)
                }
            case AF_INET where addresses[name] == nil:
                var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                if getnameinfo(address, socklen_t(address.pointee.sa_len), &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST) == 0 {
                    addresses[name] = String(cString: host)
                }
            default:
                break
            }
        }
        return (counters, addresses)
    }

    private func getActiveConnections() -> Int {
        let now = Date()
        if now.timeIntervalSince(lastConnectionCountRefresh) < 10 || isRefreshingConnections {
            return cachedActiveConnections
        }

        lastConnectionCountRefresh = now
        isRefreshingConnections = true
        connectionQueue.async { [weak self] in
            guard let self else { return }
            if let count = self.fetchActiveConnectionsViaNetstat() {
                DispatchQueue.main.async {
                    self.cachedActiveConnections = count
                }
            }
            DispatchQueue.main.async {
                self.isRefreshingConnections = false
            }
        }
        return cachedActiveConnections
    }

    private func fetchActiveConnectionsViaNetstat() -> Int? {
        let tcpOutput = runCommand("/usr/sbin/netstat", arguments: ["-an", "-p", "tcp"]) ?? ""
        let udpOutput = runCommand("/usr/sbin/netstat", arguments: ["-an", "-p", "udp"]) ?? ""

        guard !tcpOutput.isEmpty || !udpOutput.isEmpty else { return nil }

        let tcpCount = tcpOutput
            .split(whereSeparator: \.isNewline)
            .filter { line in
                let text = line.trimmingCharacters(in: .whitespaces)
                guard text.hasPrefix("tcp") else { return false }

                let cols = text.split(whereSeparator: \.isWhitespace)
                guard let state = cols.last.map(String.init) else { return false }
                return state != "LISTEN" && state != "CLOSED"
            }
            .count

        let udpCount = udpOutput
            .split(whereSeparator: \.isNewline)
            .filter { line in
                let text = line.trimmingCharacters(in: .whitespaces)
                return text.hasPrefix("udp")
            }
            .count

        return tcpCount + udpCount
    }

    private func runCommand(_ executable: String, arguments: [String]) -> String? {
        ProcessSampler.run(executable, arguments)
    }
}
