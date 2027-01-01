import Foundation

struct DiskMetrics {
    let timestamp: Date
    let volumes: [VolumeInfo]
    let readSpeed: Double // bytes per second
    let writeSpeed: Double
}

struct DiskSpaceConsumer: Identifiable {
    var id: String { path }
    let name: String
    let path: String
    let size: UInt64
}

enum DiskCleanupCategoryKey: String, CaseIterable, Codable, Identifiable {
    case caches
    case logs
    case derivedData
    case browserCaches

    var id: String { rawValue }

    var title: String {
        switch self {
        case .caches: return "App caches"
        case .logs: return "Logs"
        case .derivedData: return "Xcode build files"
        case .browserCaches: return "Browser caches"
        }
    }

    var consequence: String {
        switch self {
        case .caches: return "Apps make them again when they need them. Some may start slower the first time."
        case .logs: return "Old notes that apps keep about themselves. Only useful when something went wrong."
        case .derivedData: return "Xcode makes them again. Your next build will take longer."
        case .browserCaches: return "Sites load a little slower the first time. Bookmarks, passwords and history stay."
        }
    }
}

struct DiskCleanupCategoryStatus: Identifiable {
    let key: DiskCleanupCategoryKey
    let paths: [String]
    let size: UInt64

    var id: String { key.id }
    var title: String { key.title }
}

struct VolumeInfo {
    let name: String
    let path: String
    let total: UInt64
    let used: UInt64
    let free: UInt64
}

enum SMARTStatus {
    case verified, failing, unknown
}
