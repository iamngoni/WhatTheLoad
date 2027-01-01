//
//  WhatTheLoad
//  ReadingTests.swift
//
//  Created by Ngonidzashe Mangudya on 02/01/2027.
//  Copyright (c) 2027 Codecraft Solutions.
//

import XCTest
@testable import WhatTheLoad

@MainActor
final class ReadingTests: XCTestCase {
    private var random = SeededGenerator()

    func testReadsTheProcessList() {
        let rows = ProcessSampler.parse("""
            1  22416 6531:11.18 /sbin/launchd
          512   1024   1-02:03:04.50 /Applications/Google Chrome.app/Contents/Frameworks/Chrome Helper.app/Contents/MacOS/Chrome Helper
        broken line
        """)
        XCTAssertEqual(rows.count, 2)
        XCTAssertEqual(rows[0].pid, 1)
        XCTAssertEqual(rows[0].memory, 22_953_984)
        XCTAssertEqual(rows[0].path, "/sbin/launchd")
        XCTAssertEqual(rows[0].cpuSeconds, 391_871.18, accuracy: 0.001)
        XCTAssertEqual(rows[1].cpuSeconds, 93_784.5, accuracy: 0.001)
        XCTAssertEqual(ProcessSampler.enclosingApp(in: rows[1].path), "Google Chrome")
        XCTAssertEqual(ProcessSampler.processName(path: rows[1].path), "Chrome Helper")
        XCTAssertNil(ProcessSampler.enclosingApp(in: "/sbin/launchd"))
    }

    func testTimesSurviveARoundTrip() {
        for _ in 0..<500 {
            let seconds = Double(Int.random(in: 0..<50_000_000, using: &random)) / 100
            let minutes = Int(seconds / 60)
            let text = String(format: "%d:%05.2f", minutes, seconds - Double(minutes * 60))
            XCTAssertEqual(ProcessSampler.parseTime(Substring(text))!, seconds, accuracy: 0.011)
        }
    }

    func testShareStaysBetweenNothingAndEverything() {
        XCTAssertEqual(ProcessSampler.share(seconds: 12, before: 10, elapsed: 2, cores: 10), 10, accuracy: 0.001)
        XCTAssertEqual(ProcessSampler.share(seconds: 12, before: nil, elapsed: 0, cores: 10), 0)
        for _ in 0..<500 {
            let share = ProcessSampler.share(
                seconds: .random(in: 0...1000, using: &random),
                before: Bool.random(using: &random) ? .random(in: 0...1000, using: &random) : nil,
                elapsed: .random(in: 0...10, using: &random),
                cores: Double(Int.random(in: 1...32, using: &random))
            )
            XCTAssertTrue((0...100).contains(share))
        }
    }

    func testConnectionQuality() {
        XCTAssertNil(PingEngine.quality(of: [20, nil]).isReachable)
        let steady = PingEngine.quality(of: Array(repeating: [20, 22], count: 6).flatMap { $0 })
        XCTAssertNil(PingEngine.quality(of: [20, nil, 22, 20]).loss, "Too early to tell")
        XCTAssertEqual(steady, .init(ping: 22, jitter: 2, loss: 0, isReachable: true))
        let hiccup = PingEngine.quality(of: Array(repeating: 20, count: 15) + [800] + Array(repeating: 20, count: 15))
        XCTAssertLessThan(hiccup.jitter!, 1)
        let gone = PingEngine.quality(of: [20, nil, nil, nil, nil, nil])
        XCTAssertNil(gone.ping)
        XCTAssertEqual(gone.isReachable, false)

        for _ in 0..<300 {
            let results = (0..<Int.random(in: 10...100, using: &random)).map { _ in
                Bool.random(using: &random) ? Double.random(in: 1...900, using: &random) : nil
            }
            let quality = PingEngine.quality(of: results)
            XCTAssertTrue((0...100).contains(quality.loss!))
            XCTAssertGreaterThanOrEqual(quality.jitter ?? 0, 0)
            XCTAssertLessThan(quality.jitter ?? 0, 900)
        }
    }

    func testTrafficCountersMayStartOver() {
        XCTAssertEqual(NetworkMonitor.counterDelta(current: 4, previous: .max - 5), 10)
        for _ in 0..<500 {
            let previous = UInt32.random(in: 0 ... .max, using: &random)
            let added = UInt32.random(in: 0...1_000_000_000, using: &random)
            XCTAssertEqual(NetworkMonitor.counterDelta(current: previous &+ added, previous: previous), UInt64(added))
        }
    }

    func testFindsTheRightNetworkProblem() {
        XCTAssertNil(NetworkIncidentAnalyzer.detect(from: nil))
        XCTAssertNil(NetworkIncidentAnalyzer.detect(from: Sample.wifi()))
        XCTAssertNil(NetworkIncidentAnalyzer.detect(from: Sample.wifi(router: false)), "Some routers never answer")
        XCTAssertEqual(NetworkIncidentAnalyzer.detect(from: Sample.wifi(router: false, internet: false))?.type, .gatewayUnreachable)
        XCTAssertEqual(NetworkIncidentAnalyzer.detect(from: Sample.wifi(internet: false))?.type, .internetOutage)
        XCTAssertEqual(NetworkIncidentAnalyzer.detect(from: Sample.wifi(isDNSFailing: true))?.type, .dnsFailure)
        XCTAssertEqual(NetworkIncidentAnalyzer.detect(from: Sample.wifi(loss: 12))?.type, .unstableLink)
    }

    /// The old cleanup deleted browser profiles, and with them passwords and bookmarks.
    func testCleaningOnlyTouchesCachesAndLogs() {
        let monitor = DiskMonitor()
        for home in [FileManager.default.homeDirectoryForCurrentUser, URL(fileURLWithPath: "/Users/somebody")] {
            let allowed = ["Library/Caches/", "Library/Logs", "Library/Developer/Xcode/DerivedData"].map { home.path + "/" + $0 }
            for category in DiskCleanupCategoryKey.allCases {
                for path in monitor.categoryPaths(for: category, homeURL: home) {
                    XCTAssertTrue(allowed.contains { path.hasPrefix($0) }, path)
                }
            }
            let apps = Set(monitor.categoryPaths(for: .caches, homeURL: home))
            XCTAssertTrue(apps.isDisjoint(with: monitor.categoryPaths(for: .browserCaches, homeURL: home)))
        }
    }

    func testImportantFoldersCantBeThrownAway() {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        for path in ["/", "/Applications", home, home + "/Library", home + "/Documents", home + "/Library/Mail", home + "/.Trash/old", home + "x/a/b"] {
            XCTAssertTrue(DiskMonitor.isEssential(path), path)
        }
        XCTAssertFalse(DiskMonitor.isEssential(home + "/Library/Caches/com.example"))
        XCTAssertFalse(DiskMonitor.isEssential(home + "/Downloads/old"))
    }
}
