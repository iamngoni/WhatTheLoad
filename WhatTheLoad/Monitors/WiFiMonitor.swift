import Foundation
import CoreWLAN
import Network
import CoreLocation
import SystemConfiguration
import AppKit

@Observable
final class WiFiMonitor {
    var current: WiFiMetrics?
    private(set) var incidentSince: Date?
    var locationAuthorizationStatus: CLAuthorizationStatus = .notDetermined
    var didAttemptLocationPermissionRequest = false

    private var timer: Timer?
    private let client = CWWiFiClient.shared()
    private var routerPingEngine: PingEngine?
    private var internetPingEngine: PingEngine?
    private var locationManager: CLLocationManager?
    private var locationDelegate: WiFiLocationDelegate?
    private var dynamicStore: SCDynamicStore?
    private var currentRouterIP: String = "192.168.1.1"
    private var cachedDNSLookupTime: Double?
    private var isDNSFailing = false
    @ObservationIgnored private var isMeasuringDNS = false
    @ObservationIgnored private var lastDNSLookupAt = Date.distantPast
    private let dnsQueue = DispatchQueue(label: "WhatTheLoad.WiFiMonitor.DNS", qos: .utility)

    init() {
        dynamicStore = SCDynamicStoreCreate(nil, "WhatTheLoad.WiFiMonitor" as CFString, nil, nil)
        setupLocationManager()
    }

    var isLocationPermissionDenied: Bool {
        locationAuthorizationStatus == .denied || locationAuthorizationStatus == .restricted
    }

    var canRequestLocationPermission: Bool {
        locationAuthorizationStatus == .notDetermined
    }

    var shouldShowManualLocationSettingsFallback: Bool {
        isLocationPermissionDenied || (locationAuthorizationStatus == .notDetermined && didAttemptLocationPermissionRequest)
    }

    func requestLocationPermission() {
        guard let locationManager else { return }

        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            self.didAttemptLocationPermissionRequest = true

            NSApp.activate(ignoringOtherApps: true)
            #if DEBUG
            print("WiFiMonitor: Manual location permission request")
            #endif
            locationManager.requestAlwaysAuthorization()
            locationManager.startUpdatingLocation()

            // If macOS doesn't present a prompt (common for background menu bar apps),
            // keep the UI in a state that offers manual fallback to Settings.
            DispatchQueue.main.asyncAfter(deadline: .now() + 1.5) { [weak self] in
                guard let self else { return }
                if self.locationAuthorizationStatus == .notDetermined {
                    self.openLocationPrivacySettings()
                    self.update()
                }
            }
        }
    }

    func refresh() {
        lastDNSLookupAt = .distantPast
        update()
    }

    private func setupLocationManager() {
        let manager = CLLocationManager()
        let delegate = WiFiLocationDelegate { [weak self] status in
            guard let self else { return }
            self.locationAuthorizationStatus = status
            if status != .notDetermined {
                self.didAttemptLocationPermissionRequest = false
            }
            self.updateLocationSampling(for: status)
            self.update()
        }

        manager.delegate = delegate
        locationManager = manager
        locationDelegate = delegate

        // Check current authorization status
        let status = manager.authorizationStatus
        locationAuthorizationStatus = status
        #if DEBUG
        print("WiFiMonitor: Location authorization status: \(status.rawValue)")
        #endif
        updateLocationSampling(for: status)
    }

    func start(interval: TimeInterval = 1.0) {
        timer?.invalidate()

        // Start ping engines
        currentRouterIP = getRouterIP() ?? currentRouterIP
        routerPingEngine = PingEngine(host: currentRouterIP)
        routerPingEngine?.start()

        internetPingEngine = PingEngine(host: "1.1.1.1")
        internetPingEngine?.start()

        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            self?.update()
        }
        update()
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        routerPingEngine?.stop()
        internetPingEngine?.stop()
        routerPingEngine = nil
        internetPingEngine = nil
    }

    private func update() {
        let routerIP = getRouterIP()
        refreshRouterPingEngineIfNeeded(routerIP: routerIP)
        current = fetchMetrics(routerIP: routerIP)
        measureDNSLookupIfNeeded()
    }

    private func measureDNSLookupIfNeeded() {
        guard !isMeasuringDNS, Date().timeIntervalSince(lastDNSLookupAt) > 10 else { return }
        isMeasuringDNS = true
        lastDNSLookupAt = Date()
        dnsQueue.async { [weak self] in
            let time = Self.measureDNSLookup()
            DispatchQueue.main.async {
                self?.cachedDNSLookupTime = time
                self?.isDNSFailing = time == nil
                self?.isMeasuringDNS = false
            }
        }
    }

    private func updateLocationSampling(for status: CLAuthorizationStatus) {
        guard let locationManager else { return }

        switch status {
        case .authorizedAlways, .authorizedWhenInUse:
            locationManager.startUpdatingLocation()
        default:
            locationManager.stopUpdatingLocation()
        }
    }

    private func fetchMetrics(routerIP: String?) -> WiFiMetrics {
        let interface = client.interface()
        let router = routerIP == nil ? nil : routerPingEngine?.quality
        let internet = internetPingEngine?.quality
        let band: WiFiBand? = switch interface?.wlanChannel()?.channelBand {
        case .band2GHz: .band2_4GHz
        case .band5GHz: .band5GHz
        case .band6GHz: .band6GHz
        default: nil
        }

        func metrics(incident: NetworkIncident?) -> WiFiMetrics {
            WiFiMetrics(
                timestamp: Date(),
                ssid: interface?.ssid(),
                routerIP: routerIP,
                band: band,
                linkRate: interface?.transmitRate(),
                signalStrength: band == nil ? nil : interface?.rssiValue(),
                noiseFloor: band == nil ? nil : interface?.noiseMeasurement(),
                routerPing: router?.ping,
                routerJitter: router?.jitter,
                routerPacketLoss: router?.loss,
                internetPing: internet?.ping,
                internetJitter: internet?.jitter,
                internetPacketLoss: internet?.loss,
                isRouterReachable: router?.isReachable,
                isInternetReachable: internet?.isReachable,
                dnsLookupTime: cachedDNSLookupTime,
                dnsServer: getDNSServer(),
                isDNSFailing: isDNSFailing,
                incident: incident
            )
        }
        let incident = NetworkIncidentAnalyzer.detect(from: metrics(incident: nil))
        if incident?.type != current?.incident?.type { incidentSince = incident == nil ? nil : Date() }
        return metrics(incident: incident)
    }

    private func refreshRouterPingEngineIfNeeded(routerIP: String?) {
        guard let routerIP, routerIP != currentRouterIP else { return }

        currentRouterIP = routerIP
        routerPingEngine?.stop()
        routerPingEngine = PingEngine(host: routerIP)
        routerPingEngine?.start()
    }

    private func getRouterIP() -> String? {
        guard let store = dynamicStore else { return nil }

        if let primaryService = primaryServiceID(from: store),
           let ipv4 = SCDynamicStoreCopyValue(store, "State:/Network/Service/\(primaryService)/IPv4" as CFString) as? [String: Any],
           let router = ipv4["Router"] as? String,
           !router.isEmpty {
            return router
        }

        if let globalIPv4 = SCDynamicStoreCopyValue(store, "State:/Network/Global/IPv4" as CFString) as? [String: Any],
           let router = globalIPv4["Router"] as? String,
           !router.isEmpty {
            return router
        }

        return nil
    }

    private func primaryServiceID(from store: SCDynamicStore) -> String? {
        guard let globalIPv4 = SCDynamicStoreCopyValue(store, "State:/Network/Global/IPv4" as CFString) as? [String: Any] else {
            return nil
        }
        return globalIPv4["PrimaryService"] as? String
    }


    private nonisolated static func measureDNSLookup() -> Double? {
        let start = Date()
        var result: UnsafeMutablePointer<addrinfo>?
        let status = getaddrinfo("google.com", nil, nil, &result)
        if let result {
            freeaddrinfo(result)
        }
        guard status == 0 else { return nil }
        return Date().timeIntervalSince(start) * 1000
    }

    private func getDNSServer() -> String? {
        guard let store = dynamicStore else { return nil }

        if let primaryService = primaryServiceID(from: store),
           let dns = SCDynamicStoreCopyValue(store, "State:/Network/Service/\(primaryService)/DNS" as CFString) as? [String: Any],
           let servers = dns["ServerAddresses"] as? [String],
           let first = servers.first,
           !first.isEmpty {
            return first
        }

        if let globalDNS = SCDynamicStoreCopyValue(store, "State:/Network/Global/DNS" as CFString) as? [String: Any],
           let servers = globalDNS["ServerAddresses"] as? [String],
           let first = servers.first,
           !first.isEmpty {
            return first
        }

        return nil
    }

    private func openLocationPrivacySettings() {
        let urls = [
            "x-apple.systempreferences:com.apple.preference.security?Privacy_LocationServices",
            "x-apple.systempreferences:com.apple.settings.PrivacySecurity.extension?Privacy_LocationServices"
        ]

        for rawURL in urls {
            guard let url = URL(string: rawURL) else { continue }
            if NSWorkspace.shared.open(url) {
                return
            }
        }
    }
}

private final class WiFiLocationDelegate: NSObject, CLLocationManagerDelegate {
    private let onAuthorizationChange: (CLAuthorizationStatus) -> Void

    init(onAuthorizationChange: @escaping (CLAuthorizationStatus) -> Void) {
        self.onAuthorizationChange = onAuthorizationChange
    }

    func locationManagerDidChangeAuthorization(_ manager: CLLocationManager) {
        let status = manager.authorizationStatus
        #if DEBUG
        print("WiFiMonitor: Location authorization changed to: \(status.rawValue)")
        #endif
        onAuthorizationChange(status)
    }

    func locationManager(_ manager: CLLocationManager, didChangeAuthorization status: CLAuthorizationStatus) {
        #if DEBUG
        print("WiFiMonitor: (legacy) location authorization changed to: \(status.rawValue)")
        #endif
        onAuthorizationChange(status)
    }
}
