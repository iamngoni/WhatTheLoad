//
//  WhatTheLoad
//  ProcessMonitor.swift
//
//  Created by Ngonidzashe Mangudya on 02/01/2027.
//  Copyright (c) 2027 Codecraft Solutions.
//

import Foundation

/// Every process and the app it belongs to.
///
/// macOS only lets an app read the CPU time of its own user's processes, which
/// would leave out WindowServer and everything that runs as root. `ps` may read
/// them all, so it is asked every few seconds.
@Observable
final class ProcessMonitor {
    var current: ProcessMetrics?
    var apps: [AppLoad] = []
    var load = AppLoadHistory()
    /// A few minutes, for the trends of a selected process.
    var history: [ProcessMetrics] = []

    private var timer: Timer?
    private let queue = DispatchQueue(label: "WhatTheLoad.ProcessMonitor", qos: .utility)
    @ObservationIgnored private var isReading = false
    @ObservationIgnored private nonisolated(unsafe) var sampler = ProcessSampler()

    func start(interval: TimeInterval = 3.0) {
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
            let sample = self.sampler.sample()
            DispatchQueue.main.async {
                self.isReading = false
                if let sample { self.publish(sample) }
            }
        }
    }

    private func publish(_ sample: ProcessSampler.Sample) {
        current = sample.metrics
        history.append(sample.metrics)
        if history.count > 100 { history.removeFirst() }
        apps = sample.apps
        if let total = sample.total {
            load.add(AppLoadSample(
                date: sample.metrics.timestamp,
                total: total,
                shares: Dictionary(uniqueKeysWithValues: sample.apps.sorted { $0.cpu > $1.cpu }.prefix(12).map { ($0.name, $0.cpu) })
            ))
        }
    }
}
