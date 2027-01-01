import Foundation

struct ProcessMetrics {
    let timestamp: Date
    let processes: [ProcessDetails]
}

struct ProcessDetails: Identifiable {
    let id: Int32 // PID
    let name: String
    let executablePath: String
    /// Percent of the whole Mac.
    let cpuUsage: Double
    let memoryUsage: UInt64
}
