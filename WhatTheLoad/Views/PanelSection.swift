//
//  WhatTheLoad
//  PanelSection.swift
//
//  Created by Ngonidzashe Mangudya on 02/01/2027.
//  Copyright (c) 2027 Codecraft Solutions.
//

import Foundation

enum PanelSection: String, CaseIterable, Identifiable {
    case overview = "Overview", cpu = "CPU", gpu = "GPU", memory = "Memory", network = "Network", wifi = "Wi-Fi"
    case disk = "Disk", processes = "Processes", timeline = "Timeline", battery = "Battery", settings = "Settings"

    var id: String { rawValue }

    var symbol: String {
        switch self {
        case .overview: "square.grid.2x2"
        case .cpu: "cpu"
        case .gpu: "display"
        case .memory: "memorychip"
        case .network: "arrow.up.arrow.down"
        case .wifi: "wifi"
        case .disk: "internaldrive"
        case .processes: "list.bullet"
        case .timeline: "clock"
        case .battery: "battery.75percent"
        case .settings: "slider.horizontal.3"
        }
    }
}

/// What the panel shows. It outlives the panel, so it opens where it was left.
@Observable
final class PanelState {
    /// Nothing is drawn while the panel is closed.
    var isVisible = false
    var section = PanelSection.overview
    var range = GraphRange.minute
    var selectedProcess: Int32?
    var processSearch = ""

    func showApp(_ name: String) {
        processSearch = name
        selectedProcess = nil
        section = .processes
    }
}
