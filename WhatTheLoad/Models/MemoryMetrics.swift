import Foundation

struct MemoryMetrics {
    let timestamp: Date
    let apps: UInt64
    let wired: UInt64
    let compressed: UInt64
    let total: UInt64
    let pressure: MemoryPressure
    let swapUsed: UInt64

    var used: UInt64 { min(total, apps + wired + compressed) }
    /// Includes cached files, which macOS gives back when an app needs the room.
    var free: UInt64 { total - used }
    var usedPercent: Double { total > 0 ? Double(used) / Double(total) * 100 : 0 }
}

enum MemoryPressure {
    case normal, warning, critical

    var description: String {
        switch self {
        case .normal: "Normal"
        case .warning: "High"
        case .critical: "Critical"
        }
    }
}
