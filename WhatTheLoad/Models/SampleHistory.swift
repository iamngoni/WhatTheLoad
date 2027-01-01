//
//  WhatTheLoad
//  SampleHistory.swift
//
//  Created by Ngonidzashe Mangudya on 02/01/2027.
//  Copyright (c) 2027 Codecraft Solutions.
//

import Foundation

struct SamplePoint: Equatable {
    let date: Date
    let value: Double
}

/// The last hour of one reading, averaged into evenly spaced points for graphs.
struct SampleHistory {
    static let retention: TimeInterval = 3600

    private(set) var samples: [SamplePoint]

    init(samples: [SamplePoint] = []) {
        self.samples = samples
    }

    mutating func add(_ value: Double, at date: Date = Date()) {
        guard value.isFinite else { return }
        samples.append(SamplePoint(date: date, value: value))
        // Trim in batches so that adding stays cheap.
        if let first = samples.first, date.timeIntervalSince(first.date) > Self.retention + 60 {
            samples.removeAll { date.timeIntervalSince($0.date) > Self.retention }
        }
    }

    func points(last duration: TimeInterval, buckets: Int = 60, now: Date = Date()) -> [SamplePoint] {
        let recent = samples.suffix(where: { now.timeIntervalSince($0.date) <= duration })
        guard recent.count > buckets else { return Array(recent) }

        let width = duration / Double(buckets)
        var result: [SamplePoint] = []
        var bucket = Int.min, sum = 0.0, count = 0, last = now
        func close() {
            if count > 0 { result.append(SamplePoint(date: last, value: sum / Double(count))) }
        }
        for sample in recent {
            // Buckets are fixed in time, so finished points never move about.
            let index = Int((sample.date.timeIntervalSinceReferenceDate / width).rounded(.down))
            if index != bucket {
                close()
                (bucket, sum, count) = (index, 0, 0)
            }
            sum += sample.value
            count += 1
            last = sample.date
        }
        close()
        return result
    }

    func average(last duration: TimeInterval, now: Date = Date()) -> Double? {
        let recent = samples.suffix(where: { now.timeIntervalSince($0.date) <= duration })
        guard !recent.isEmpty else { return nil }
        return recent.reduce(0) { $0 + $1.value } / Double(recent.count)
    }
}

extension Array {
    /// The trailing elements that match, without looking at the rest.
    func suffix(where matches: (Element) -> Bool) -> ArraySlice<Element> {
        var start = endIndex
        while start > startIndex, matches(self[start - 1]) { start -= 1 }
        return self[start...]
    }
}
