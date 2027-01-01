//
//  WhatTheLoad
//  AppLoad.swift
//
//  Created by Ngonidzashe Mangudya on 02/01/2027.
//  Copyright (c) 2027 Codecraft Solutions.
//

import Foundation

/// One app's part of the whole Mac's CPU and the memory it holds.
struct AppLoad: Identifiable, Equatable {
    var id: String { name }
    let name: String
    let cpu: Double
    let memory: UInt64
}

struct AppLoadSample {
    let date: Date
    let total: Double
    let shares: [String: Double]
}

struct AppLoadPoint: Equatable {
    let date: Date
    /// One value per requested app, then everything else.
    let values: [Double]
    var total: Double { values.reduce(0, +) }
}

/// The last hour of CPU load, split by app.
struct AppLoadHistory {
    private(set) var samples: [AppLoadSample] = []

    mutating func add(_ sample: AppLoadSample) {
        samples.append(sample)
        if let first = samples.first, sample.date.timeIntervalSince(first.date) > SampleHistory.retention + 60 {
            samples.removeAll { sample.date.timeIntervalSince($0.date) > SampleHistory.retention }
        }
    }

    /// The busiest apps, averaged over a few samples so that the order doesn't flicker.
    func busiest(_ count: Int, over duration: TimeInterval = 10, now: Date = Date()) -> [(name: String, share: Double)] {
        let recent = samples.suffix(where: { now.timeIntervalSince($0.date) <= duration })
        guard !recent.isEmpty else { return [] }
        var sums: [String: Double] = [:]
        for sample in recent { sums.merge(sample.shares, uniquingKeysWith: +) }
        let size = Double(recent.count)
        let apps: [(name: String, share: Double)] = sums.map { (name: $0.key, share: $0.value / size) }
        let sorted = apps.sorted { first, second in
            first.share == second.share ? first.name < second.name : first.share > second.share
        }
        return Array(sorted.prefix(count))
    }

    func total(over duration: TimeInterval = 10, now: Date = Date()) -> Double? {
        let recent = samples.suffix(where: { now.timeIntervalSince($0.date) <= duration })
        guard !recent.isEmpty else { return nil }
        return recent.reduce(0) { $0 + $1.total } / Double(recent.count)
    }

    func points(for names: [String], last duration: TimeInterval, buckets: Int = 60, now: Date = Date()) -> [AppLoadPoint] {
        let recent = samples.suffix(where: { now.timeIntervalSince($0.date) <= duration })
        let width = duration / Double(buckets)
        var groups: [[AppLoadSample]] = recent.map { [$0] }
        if recent.count > buckets {
            let byBucket = Dictionary(grouping: recent) { Int(($0.date.timeIntervalSinceReferenceDate / width).rounded(.down)) }
            groups = byBucket.keys.sorted().compactMap { byBucket[$0] }
        }

        return groups.map { group in
            let size = Double(group.count)
            let named: [Double] = names.map { name in
                let sum: Double = group.reduce(0) { $0 + ($1.shares[name] ?? 0) }
                return sum / size
            }
            let sum: Double = group.reduce(0) { $0 + $1.total }
            let rest = max(0, sum / size - named.reduce(0, +))
            return AppLoadPoint(date: group[group.count - 1].date, values: named + [rest])
        }
    }
}
