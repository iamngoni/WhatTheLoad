//
//  WhatTheLoad
//  UpdateCoordinatorTests.swift
//
//  Created by Ngonidzashe Mangudya on 02/01/2027.
//  Copyright (c) 2027 Codecraft Solutions.
//

import XCTest
@testable import WhatTheLoad

@MainActor
final class UpdateCoordinatorTests: XCTestCase {
    private let feed = "https://github.com/iamngoni/WhatTheLoad/releases/latest/download/appcast.xml"
    private let key = Data(repeating: 7, count: 32).base64EncodedString()

    func testReleaseConfigurationEnablesUpdates() {
        XCTAssertNotNil(UpdateConfiguration(info: ["SUFeedURL": feed, "SUPublicEDKey": key]))
    }

    func testIncompleteOrInsecureConfigurationDisablesUpdates() {
        XCTAssertNil(UpdateConfiguration(info: [:]))
        XCTAssertNil(UpdateConfiguration(info: ["SUFeedURL": "", "SUPublicEDKey": ""]))
        XCTAssertNil(UpdateConfiguration(info: ["SUFeedURL": feed, "SUPublicEDKey": "short"]))
        XCTAssertNil(UpdateConfiguration(info: ["SUFeedURL": "http://example.com/a.xml", "SUPublicEDKey": key]))
    }

    /// Random busy/idle sequences (seeded): an update installs exactly once,
    /// at the first idle moment, and never while the user is busy.
    func testInstallsOnceAtFirstIdleMoment() {
        var seed: UInt64 = 20270102
        func nextBool() -> Bool {
            seed = seed &* 6364136223846793005 &+ 1442695040888963407
            return (seed >> 33) & 3 == 0
        }
        for _ in 0..<200 {
            let idle = (0..<12).map { _ in nextBool() }
            var step = 0
            var installs: [Int] = []
            let coordinator = UpdateCoordinator(info: [:])
            coordinator.canInstall = { idle[step] }
            coordinator.installWhenIdle { installs.append(step) }
            for next in 1..<idle.count {
                step = next
                coordinator.attemptPendingInstall()
            }
            XCTAssertEqual(installs, idle.firstIndex(of: true).map { [$0] } ?? [])
            coordinator.canInstall = { true }
            coordinator.attemptPendingInstall()
            XCTAssertEqual(installs.count, 1)
        }
    }
}
