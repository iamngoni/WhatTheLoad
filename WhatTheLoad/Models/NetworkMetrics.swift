import Foundation

struct NetworkMetrics {
    let timestamp: Date
    let uploadSpeed: Double // bytes per second
    let downloadSpeed: Double
    /// Such as "Wi-Fi" or "USB Ethernet". None without a connection.
    let connectionName: String?
    let interfaceName: String?
    let localIP: String?
    let activeConnections: Int
}
