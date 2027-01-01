//
//  WhatTheLoad
//  ScreenTests.swift
//
//  Created by Ngonidzashe Mangudya on 02/01/2027.
//  Copyright (c) 2027 Codecraft Solutions.
//

import SwiftUI
import XCTest
@testable import WhatTheLoad

/// Draws every screen in light and dark. Set SHOTS to a folder to keep the pictures.
@MainActor
final class ScreenTests: XCTestCase {
    func testEveryScreenDraws() throws {
        for section in PanelSection.allCases {
            try draw(section.rawValue, Sample.monitors()) { $0.section = section }
        }
    }

    func testSpecialCases() throws {
        try draw("Empty", MonitorCoordinator(), Sample.emptyHistory)
        for section in PanelSection.allCases where section != .settings && section != .overview {
            try draw("Empty \(section.rawValue)", MonitorCoordinator(), Sample.emptyHistory) { $0.section = section }
        }

        let down = Sample.monitors()
        down.wifi.current = Sample.wifi(
            internet: false, incident: NetworkIncidentAnalyzer.detect(from: Sample.wifi(internet: false))
        )
        try draw("Internet down", down) { $0.section = .network }
        try draw("Internet down, Wi-Fi", down) { $0.section = .wifi }

        let off = Sample.monitors()
        off.wifi.current = Sample.wifi(isOn: false)
        try draw("Wi-Fi off", off) { $0.section = .wifi }

        let hidden = Sample.monitors()
        hidden.wifi.current = Sample.wifi(name: nil)
        try draw("Wi-Fi name hidden", hidden) { $0.section = .wifi }

        try draw("Process open", Sample.monitors()) {
            $0.section = .processes
            $0.selectedProcess = 500
        }
    }

    /// Real readings of this Mac. Only with LIVE set, because it takes a while.
    func testLiveReadings() async throws {
        let environment = ProcessInfo.processInfo.environment
        try XCTSkipIf((environment["LIVE"] ?? "").isEmpty)
        let monitors = MonitorCoordinator()
        monitors.startAll()
        try await Task.sleep(for: .seconds(25))
        await monitors.network.countOpenConnections()
        XCTAssertGreaterThan(monitors.network.openConnections ?? 0, 0)
        var report = ""
        let readings: [Any?] = [
            monitors.cpu.current, monitors.gpu.current, monitors.gpu.sensors, monitors.memory.current, monitors.network.current,
            monitors.wifi.current, monitors.battery.current, monitors.disk.current, CPUTopology.current,
            monitors.processes.load.busiest(8), monitors.processes.load.total()
        ]
        for reading in readings { dump(reading, to: &report) }
        try report.write(toFile: XCTUnwrap(environment["SHOTS"]) + "/live.txt", atomically: true, encoding: .utf8)
        for section in PanelSection.allCases {
            try draw("Live \(section.rawValue)", monitors) { $0.section = section }
        }
        monitors.stopAll()
    }

    private func draw(
        _ name: String,
        _ monitors: MonitorCoordinator,
        _ history: HistoryStore? = nil,
        setUp: (PanelState) -> Void = { _ in }
    ) throws {
        let state = PanelState()
        state.isVisible = true
        setUp(state)
        let store = history ?? Sample.history()
        for (theme, appearance) in [("light", NSAppearance.Name.aqua), ("dark", .darkAqua)] {
            for height in [Theme.panelSize.height, 1100] {
                let view = NSHostingView(rootView: DashboardView(monitors: monitors, historyStore: store, state: state, height: height))
                let window = NSWindow(contentRect: NSRect(x: -4000, y: -4000, width: Theme.panelSize.width, height: height), styleMask: .borderless, backing: .buffered, defer: false)
                window.isReleasedWhenClosed = false
                window.appearance = NSAppearance(named: appearance)
                window.contentView = view
                view.layoutSubtreeIfNeeded()
                RunLoop.main.run(until: Date().addingTimeInterval(0.05))
                XCTAssertEqual(view.fittingSize.width, Theme.panelSize.width, accuracy: 1, name)

                let bitmap = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: view.bounds))
                view.cacheDisplay(in: view.bounds, to: bitmap)
                let image = try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
                XCTAssertGreaterThan(image.count, 8000, "\(name) looks empty")
                if let folder = ProcessInfo.processInfo.environment["SHOTS"] {
                    let size = height == 1100 ? "tall" : "panel"
                    try image.write(to: URL(fileURLWithPath: folder).appendingPathComponent("\(name) \(theme) \(size).png"))
                }
                window.contentView = nil
            }
        }
    }
}

extension Sample {
    static var emptyHistory: HistoryStore { HistoryStore(isPersistent: false) }
}
