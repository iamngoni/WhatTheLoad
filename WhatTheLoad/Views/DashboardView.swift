//
//  WhatTheLoad
//  DashboardView.swift
//
//  Created by Ngonidzashe Mangudya on 02/01/2027.
//  Copyright (c) 2027 Codecraft Solutions.
//

import SwiftUI

struct DashboardView: View {
    let monitors: MonitorCoordinator
    let historyStore: HistoryStore
    @Bindable var state: PanelState
    var height = Theme.panelSize.height

    var body: some View {
        HStack(spacing: 0) {
            rail
            if state.isVisible {
                ScrollView {
                    section
                        .font(.system(size: 13).monospacedDigit())
                        .foregroundStyle(Theme.ink)
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .id(state.section)
            } else {
                Spacer()
            }
        }
        .frame(width: Theme.panelSize.width, height: height)
        .background(Theme.ground)
    }

    @ViewBuilder private var section: some View {
        switch state.section {
        case .overview: OverviewSection(monitors: monitors, state: state)
        case .cpu: CPUSection(monitors: monitors, state: state)
        case .gpu: GPUSection(monitors: monitors, state: state)
        case .memory: MemorySection(monitors: monitors, state: state)
        case .network: NetworkSection(monitors: monitors, state: state)
        case .wifi: WiFiSection(monitors: monitors)
        case .disk: DiskSection(monitor: monitors.disk, state: state)
        case .processes: ProcessesSection(monitor: monitors.processes, state: state)
        case .timeline: TimelineSection(monitors: monitors, historyStore: historyStore)
        case .battery: BatterySection(monitors: monitors, historyStore: historyStore)
        case .settings: SettingsView(monitors: monitors, historyStore: historyStore)
        }
    }

    private var rail: some View {
        VStack(spacing: 4) {
            ForEach(PanelSection.allCases.filter { $0 != .settings }) { railButton($0) }
            Spacer()
            railButton(.settings)
            Button { NSApp.terminate(nil) } label: { RailIcon(symbol: "power", isSelected: false) }
                .buttonStyle(.plain)
                .help("Quit WhatTheLoad")
                .accessibilityLabel("Quit WhatTheLoad")
        }
        .padding(.vertical, 10)
        .frame(width: 44)
        .background(Theme.rail)
    }

    private func railButton(_ section: PanelSection) -> some View {
        Button { state.section = section } label: {
            RailIcon(symbol: section.symbol, isSelected: state.section == section)
        }
        .buttonStyle(.plain)
        .help(section.rawValue)
        .accessibilityLabel(section.rawValue)
        .accessibilityAddTraits(state.section == section ? .isSelected : [])
    }
}

struct RailIcon: View {
    let symbol: String
    let isSelected: Bool
    @State private var isHovered = false

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: 15))
            .foregroundStyle(isSelected ? Theme.load1 : isHovered ? Theme.ink : Theme.inkSoft)
            .frame(width: 32, height: 32)
            .background(isSelected ? Theme.selected : .clear, in: RoundedRectangle(cornerRadius: 8))
            .contentShape(Rectangle())
            .onHover { isHovered = $0 }
    }
}
