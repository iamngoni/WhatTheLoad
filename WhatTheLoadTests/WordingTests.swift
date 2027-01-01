//
//  WhatTheLoad
//  WordingTests.swift
//
//  Created by Ngonidzashe Mangudya on 02/01/2027.
//  Copyright (c) 2027 Codecraft Solutions.
//

import XCTest
@testable import WhatTheLoad

@MainActor
final class WordingTests: XCTestCase {
    private var random = SeededGenerator()

    func testSizesAndRates() {
        XCTAssertEqual(Format.storage(0), "0 KB")
        XCTAssertEqual(Format.storage(994_662_584_320), "995 GB")
        XCTAssertEqual(Format.storage(999_600_000), "1 GB")
        XCTAssertEqual(Format.rate(4_210_000), "4.2 MB/s")
        XCTAssertEqual(Format.rate(-3), "0 KB/s")
        XCTAssertEqual(Format.memory(38_654_705_664), "36 GB")
        XCTAssertEqual(Format.memory(512 * 1_048_576), "512 MB")
        XCTAssertEqual(Format.percent(0.4), "<1%")
        XCTAssertEqual(Format.percent(0), "0%")
    }

    func testSizesAreNeverLongerThanTheirColumn() {
        for _ in 0..<3000 {
            let value = pow(10, Double.random(in: 0...14, using: &random))
            XCTAssertLessThanOrEqual(Format.storage(UInt64(value)).count, 7)
            XCTAssertLessThanOrEqual(Format.rate(value).count, 9)
        }
    }

    func testDurations() {
        XCTAssertEqual(Format.duration(190 * 60), "3 h 10 min")
        XCTAssertEqual(Format.duration(52 * 3600), "2 d 4 h")
        XCTAssertEqual(Format.spokenDuration(3600), "1 hour")
        XCTAssertEqual(Format.spokenDuration(3660), "1 hour 1 minute")
        XCTAssertEqual(Format.ago(Date().addingTimeInterval(-40)), "40 s ago")
    }

    func testAnswers() {
        XCTAssertEqual(Answers.overview(total: nil, busiest: nil), "Taking the first readings")
        XCTAssertEqual(Answers.overview(total: 5, busiest: ("Xcode", 4)), "Your Mac is taking it easy")
        XCTAssertEqual(Answers.overview(total: 60, busiest: ("Xcode", 48)), "Xcode is doing most of the work right now")
        XCTAssertEqual(Answers.cpu(cores: [90, 80, 10, 5], isThrottled: false), "Two of your 4 cores are working hard")
        XCTAssertEqual(Answers.cpu(cores: [1, 2], isThrottled: false), "All 2 cores have room to spare")
        XCTAssertEqual(Answers.disk(free: 5, total: 100, cleanable: 0), "Your disk is nearly full")
        XCTAssertEqual(Answers.disk(free: 5, total: 100, cleanable: 27_000_000_000), "Your disk is nearly full, but 27 GB can go")
        XCTAssertEqual(Answers.timeline(problems: 2, range: .last24h), "Two things needed a look today")
        XCTAssertEqual(Answers.network(download: 0, upload: 0, incident: nil, isConnected: false), "This Mac isn’t connected to a network")
        XCTAssertEqual(Answers.battery(Sample.battery), "About 3 hours 10 minutes left")
    }

    func testMenuBarHoldsThreeItems() {
        let settings = AppSettings.shared
        let before = settings.menuBarItems
        defer { settings.menuBarItems = before }
        settings.menuBarItems = MenuBarItem.allCases
        XCTAssertEqual(settings.menuBarItems.count, 3)
    }
}
