//
//  WhatTheLoad
//  GPUMonitor.swift
//
//  Created by Ngonidzashe Mangudya on 02/01/2027.
//  Copyright (c) 2027 Codecraft Solutions.
//

import Foundation
import IOKit

/// Graphics load, together with the temperatures read from the SMC.
@Observable
final class GPUMonitor {
    var current: GPUMetrics?
    var sensors = SensorReadings()
    var usage = SampleHistory()

    private var timer: Timer?
    @ObservationIgnored private var isReading = false
    private let queue = DispatchQueue(label: "WhatTheLoad.GPUMonitor", qos: .utility)
    @ObservationIgnored private nonisolated(unsafe) var reader: SensorReader?

    func start(interval: TimeInterval = 2.0) {
        timer?.invalidate()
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
        guard !isReading else { return }
        isReading = true
        queue.async { [weak self] in
            guard let self else { return }
            let reader = self.reader ?? SensorReader()
            self.reader = reader
            let sensors = reader.read()
            let metrics = Self.readGPU()
            DispatchQueue.main.async {
                self.isReading = false
                self.sensors = sensors
                self.current = metrics
                if let metrics { self.usage.add(metrics.usage, at: metrics.timestamp) }
            }
        }
    }

    private nonisolated static func readGPU() -> GPUMetrics? {
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, IOServiceMatching("IOAccelerator"), &iterator) == KERN_SUCCESS else { return nil }
        defer { IOObjectRelease(iterator) }

        var busiest: GPUMetrics?
        var service = IOIteratorNext(iterator)
        while service != 0 {
            let statistics = IORegistryEntryCreateCFProperty(service, "PerformanceStatistics" as CFString, kCFAllocatorDefault, 0)?
                .takeRetainedValue() as? [String: Any]
            IOObjectRelease(service)
            func number(_ key: String) -> Double? { (statistics?[key] as? NSNumber)?.doubleValue }
            if let usage = number("Device Utilization %"), usage >= (busiest?.usage ?? 0) {
                busiest = GPUMetrics(
                    timestamp: Date(),
                    usage: min(100, usage),
                    rendering: number("Renderer Utilization %"),
                    tiling: number("Tiler Utilization %"),
                    memoryInUse: number("In use system memory").map { UInt64(max(0, $0)) }
                )
            }
            service = IOIteratorNext(iterator)
        }
        return busiest
    }
}
