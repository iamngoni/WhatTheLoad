//
//  WhatTheLoad
//  Sample.swift
//
//  Created by Ngonidzashe Mangudya on 02/01/2027.
//  Copyright (c) 2027 Codecraft Solutions.
//

import Foundation
@testable import WhatTheLoad

/// A busy Mac to draw and test with.
@MainActor
enum Sample {
    static let battery = BatteryMetrics(
        timestamp: Date(), chargePercent: 78, isCharging: false, health: 87, cycleCount: 212,
        temperature: 31, timeRemaining: 190 * 60, powerDraw: 18.4, powerSource: .battery
    )

    static func wifi(
        name: String? = "Home", router: Bool = true, internet: Bool = true, isDNSFailing: Bool = false,
        loss: Double = 0, isOn: Bool = true, incident: NetworkIncident? = nil
    ) -> WiFiMetrics {
        WiFiMetrics(
            timestamp: Date(), ssid: isOn ? name : nil, routerIP: isOn ? "192.168.1.1" : nil,
            band: isOn ? .band5GHz : nil, linkRate: isOn ? 866 : nil, signalStrength: isOn ? -52 : nil, noiseFloor: isOn ? -94 : nil,
            routerPing: router && isOn ? 3 : nil, routerJitter: isOn ? 1 : nil, routerPacketLoss: router ? 0 : 100,
            internetPing: internet && isOn ? 24 : nil, internetJitter: isOn ? 4 : nil, internetPacketLoss: internet ? loss : 100,
            isRouterReachable: isOn ? router : nil, isInternetReachable: isOn ? internet : nil,
            dnsLookupTime: internet && isOn ? 18 : nil, dnsServer: isOn ? "192.168.1.1" : nil, isDNSFailing: isDNSFailing, incident: incident
        )
    }

    static func monitors() -> MonitorCoordinator {
        let monitors = MonitorCoordinator()
        var random = SeededGenerator()
        let now = Date()
        let apps: [(name: String, cpu: Double, memory: UInt64)] = [
            ("Xcode", 31, 9_400), ("Google Chrome", 12, 6_100), ("Zoba", 6, 2_300), ("WindowServer", 4, 900),
            ("Slack", 2, 1_400), ("Music", 1, 420), ("WhatTheLoad", 0.4, 90)
        ]
        func wave(_ second: Int, _ length: Double) -> Double { (sin(Double(second) / length) + 1) / 2 }

        for second in stride(from: -3600, through: 0, by: 3) {
            let date = now.addingTimeInterval(Double(second))
            var shares: [String: Double] = [:]
            for (index, app) in apps.enumerated() {
                shares[app.name] = app.cpu * (0.55 + 0.6 * wave(second, 9 + Double(index) * 5)) * .random(in: 0.9...1.1, using: &random)
            }
            monitors.processes.load.add(AppLoadSample(date: date, total: shares.values.reduce(3, +), shares: shares))
            monitors.cpu.usage.add(40 + 30 * wave(second, 14), at: date)
            monitors.gpu.usage.add(20 + 25 * wave(second, 11), at: date)
            monitors.memory.usage.add(Double(25_000_000_000 + 1_500_000_000 * wave(second, 40)), at: date)
            monitors.network.download.add(4_200_000 * wave(second, 8) * .random(in: 0.7...1.2, using: &random), at: date)
            monitors.network.upload.add(600_000 * wave(second, 13), at: date)
            monitors.disk.reading.add(38_000_000 * wave(second, 6), at: date)
            monitors.disk.writing.add(12_000_000 * wave(second, 10), at: date)
        }

        let processes = apps.enumerated().map { index, app in
            ProcessDetails(id: Int32(500 + index), name: app.name, executablePath: "/Applications/\(app.name).app/Contents/MacOS/\(app.name)",
                           cpuUsage: app.cpu, memoryUsage: app.memory * 1_048_576)
        }
        monitors.processes.apps = apps.map { AppLoad(name: $0.name, cpu: $0.cpu, memory: $0.memory * 1_048_576) }
        monitors.processes.current = ProcessMetrics(timestamp: now, processes: processes)
        monitors.processes.history = (0..<20).map { ProcessMetrics(timestamp: now.addingTimeInterval(Double($0 - 19) * 3), processes: processes) }
        monitors.cpu.current = CPUMetrics(
            timestamp: now, totalUsage: 57,
            perCoreUsage: (0..<14).map { _ in .random(in: 5...95, using: &random) }, temperature: 68, isThrottled: false
        )
        monitors.gpu.current = GPUMetrics(timestamp: now, usage: 38, rendering: 34, tiling: 12, memoryInUse: 2_400_000_000)
        monitors.gpu.sensors = SensorReadings(cpuTemperature: 68, gpuTemperature: 55, systemPower: 23.5)
        monitors.memory.current = MemoryMetrics(
            timestamp: now, apps: 19_000_000_000, wired: 3_900_000_000, compressed: 2_800_000_000,
            total: 38_654_705_664, pressure: .normal, swapUsed: 1_200_000_000
        )
        monitors.network.current = NetworkMetrics(
            timestamp: now, uploadSpeed: 410_000, downloadSpeed: 4_200_000, connectionName: "Wi-Fi",
            interfaceName: "en0", localIP: "192.168.1.24"
        )
        monitors.network.openConnections = 84
        monitors.wifi.current = wifi()
        monitors.disk.current = DiskMetrics(timestamp: now, volumes: [
            VolumeInfo(name: "Macintosh HD", path: "/", total: 994_000_000_000, used: 782_000_000_000, free: 212_000_000_000),
            VolumeInfo(name: "Backup", path: "/Volumes/Backup", total: 2_000_000_000_000, used: 900_000_000_000, free: 1_100_000_000_000)
        ], readSpeed: 38_000_000, writeSpeed: 12_000_000)
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        monitors.disk.cleanupCategories = zip(DiskCleanupCategoryKey.allCases, [6_200_000_000, 310_000_000, 21_400_000_000, 0] as [UInt64])
            .map { DiskCleanupCategoryStatus(key: $0, paths: [], size: $1) }
        monitors.disk.largestConsumers = [("Developer/Projects", 184), ("Movies/Recordings", 62), ("Library/Containers/com.example.a-very-long-name", 38)]
            .map { DiskSpaceConsumer(name: $0.0, path: home + "/" + $0.0, size: $0.1 * 1_000_000_000) }
        monitors.disk.largestCacheEntries = [DiskSpaceConsumer(name: "Homebrew", path: home + "/Library/Caches/Homebrew", size: 2_100_000_000)]
        monitors.disk.lastSpaceAnalysisAt = now.addingTimeInterval(-240)
        monitors.battery.current = battery
        return monitors
    }

    static func history() -> HistoryStore {
        let store = HistoryStore(isPersistent: false)
        let now = Date()
        store.snapshots = (0..<1440).map { minute in
            let wave = (sin(Double(minute) / 90) + 1) / 2
            return MetricSnapshot(
                timestamp: now.addingTimeInterval(Double(-minute) * 60), cpuUsage: 10 + 60 * wave, memoryUsedPercent: 55 + 20 * wave,
                memoryPressureScore: 1, networkDownload: 5_000_000 * wave, networkUpload: 800_000 * (1 - wave), diskFreePercent: 21,
                batteryPercent: 30 + 65 * wave, batteryIsCharging: false
            )
        }
        func event(_ hours: Double, _ severity: TimelineSeverity, _ category: TimelineCategory, _ title: String, _ message: String) -> TimelineEvent {
            TimelineEvent(timestamp: now.addingTimeInterval(-hours * 3600), severity: severity, category: category, title: title, message: message)
        }
        store.events = [
            event(1, .info, .network, "The connection is back", "It was gone for 4 minutes."),
            event(1.1, .critical, .network, "The internet is down, but your router is fine", "Restart the router, or ask your provider if there is an outage."),
            event(5, .warning, .system, "The CPU is very busy", "It is at 97%. Xcode uses the most."),
            event(9, .info, .disk, "Cleaned App caches", "4.1 GB is free again.")
        ]
        return store
    }
}
