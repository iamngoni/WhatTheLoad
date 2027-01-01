import Foundation

struct WiFiMetrics {
    let timestamp: Date
    let ssid: String?
    let routerIP: String?
    let band: WiFiBand?
    let linkRate: Double? // Mbps
    let signalStrength: Int? // dBm
    let noiseFloor: Int? // dBm
    let routerPing: Double?
    let routerJitter: Double?
    let routerPacketLoss: Double?
    let internetPing: Double?
    let internetJitter: Double?
    let internetPacketLoss: Double?
    /// None until there have been a few attempts.
    let isRouterReachable: Bool?
    let isInternetReachable: Bool?
    let dnsLookupTime: Double?
    let dnsServer: String?
    /// A lookup was tried and failed.
    let isDNSFailing: Bool
    let incident: NetworkIncident?

    var isConnected: Bool { band != nil || (linkRate ?? 0) > 0 }
}

enum WiFiBand {
    case band2_4GHz, band5GHz, band6GHz

    var description: String {
        switch self {
        case .band2_4GHz: "2.4 GHz"
        case .band5GHz: "5 GHz"
        case .band6GHz: "6 GHz"
        }
    }
}
