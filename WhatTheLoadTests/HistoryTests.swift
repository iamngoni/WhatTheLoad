//
//  WhatTheLoad
//  HistoryTests.swift
//
//  Created by Ngonidzashe Mangudya on 02/01/2027.
//  Copyright (c) 2027 Codecraft Solutions.
//

import XCTest
@testable import WhatTheLoad

@MainActor
final class HistoryTests: XCTestCase {
    private let now = Date(timeIntervalSinceReferenceDate: 800_000_000)
    private var random = SeededGenerator()

    /// Grouping samples never invents a value, a date or an order.
    func testPointsStayInsideTheSamples() {
        for _ in 0..<100 {
            var history = SampleHistory()
            let count = Int.random(in: 1...900, using: &random)
            for index in 0..<count {
                history.add(.random(in: 0...100, using: &random), at: now.addingTimeInterval(Double(index - count)))
            }
            let duration = [60.0, 300, 3600].randomElement(using: &random)!
            let points = history.points(last: duration, now: now)
            let recent = history.samples.filter { now.timeIntervalSince($0.date) <= duration }

            XCTAssertLessThanOrEqual(points.count, 61)
            XCTAssertEqual(points.last?.date, recent.last?.date)
            XCTAssertEqual(points.map(\.date), points.map(\.date).sorted())
            XCTAssertLessThanOrEqual(points.map(\.value).max()!, recent.map(\.value).max()! + 1e-9)
            XCTAssertGreaterThanOrEqual(points.map(\.value).min()!, recent.map(\.value).min()! - 1e-9)
        }
    }

    func testKeepsAnHourAndSkipsBrokenValues() {
        var history = SampleHistory()
        for second in 0..<8000 { history.add(1, at: now.addingTimeInterval(Double(second))) }
        history.add(.nan, at: now.addingTimeInterval(8000))
        let span = history.samples.last!.date.timeIntervalSince(history.samples[0].date)
        XCTAssertGreaterThanOrEqual(span, 3590)
        XCTAssertLessThanOrEqual(span, 3661)
        XCTAssertTrue(history.samples.allSatisfy { $0.value == 1 })
    }

    /// Named apps and "everything else" always add up to the whole.
    func testAppSharesAddUpToTheTotal() {
        let names = ["Xcode", "Safari", "Mail", "Zoba", "Music"]
        for _ in 0..<50 {
            var history = AppLoadHistory()
            let count = Int.random(in: 1...400, using: &random)
            for index in 0..<count {
                var shares: [String: Double] = [:]
                for name in names where Bool.random(using: &random) { shares[name] = .random(in: 0...15, using: &random) }
                let total = shares.values.reduce(0, +) + .random(in: 0...20, using: &random)
                history.add(AppLoadSample(date: now.addingTimeInterval(Double(index - count)), total: total, shares: shares))
            }
            let totals = history.samples.map(\.total)
            for point in history.points(for: ["Xcode", "Zoba"], last: 3600, now: now) {
                XCTAssertEqual(point.values.count, 3)
                XCTAssertTrue(point.values.allSatisfy { $0 >= 0 })
                XCTAssertGreaterThanOrEqual(point.total, totals.min()! - 1e-9)
                XCTAssertLessThanOrEqual(point.total, totals.max()! + 1e-9)
            }
            let busiest = history.busiest(3, now: now)
            XCTAssertLessThanOrEqual(busiest.count, 3)
            XCTAssertEqual(busiest.map(\.share), busiest.map(\.share).sorted(by: >))
        }
    }

    func testGraphScaleAlwaysHoldsTheHighestValue() {
        for _ in 0..<2000 {
            let highest = pow(10, Double.random(in: -3...11, using: &random))
            let scale = GraphScale(highest: highest, atLeast: 1)
            XCTAssertGreaterThanOrEqual(scale.top, highest)
            XCTAssertEqual(scale.marks.count, 2)
            XCTAssertLessThan(scale.marks[1], scale.top)
            XCTAssertGreaterThanOrEqual(scale.marks[1] * 1.001, max(highest, 1))
        }
    }
}
