//
//  WhatTheLoad
//  OverviewSection.swift
//
//  Created by Ngonidzashe Mangudya on 02/01/2027.
//  Copyright (c) 2027 Codecraft Solutions.
//

import SwiftUI

struct OverviewSection: View {
    let monitors: MonitorCoordinator
    let state: PanelState
    @State private var picked: Date?

    var body: some View {
        let load = monitors.processes.load
        let busiest = load.busiest(3)
        let names = busiest.map(\.name)
        let points = load.points(for: names, last: state.range.duration)
        let moment = picked.flatMap { date in points.first { $0.date == date } }

        VStack(alignment: .leading, spacing: 0) {
            SectionHead(answer: Answers.overview(total: load.total(), busiest: busiest.first)) {
                if let moment {
                    Text("CPU \(Format.percent(moment.total)) \(Format.ago(moment.date, now: points.last?.date ?? moment.date))")
                } else if let usage = load.total() {
                    Text("CPU \(Format.percent(usage)) now")
                } else {
                    Text("This takes a few seconds")
                }
            } control: {
                if !points.isEmpty { RangePicker(range: Bindable(state).range) }
            }

            LoadGraph(points: points, duration: state.range.duration, picked: $picked)
                .onTapGesture { state.section = .cpu }

            VStack(spacing: 0) {
                ForEach(Array(names.enumerated()), id: \.element) { index, name in
                    Button { state.showApp(name) } label: {
                        KeyRow(
                            color: LoadGraph.colors[index],
                            name: name,
                            value: Format.percent(moment?.values[index] ?? busiest[index].share)
                        )
                    }
                    .buttonStyle(.plain)
                    .help("Show in Processes")
                }
                if let total = load.total() {
                    KeyRow(
                        color: Theme.loadRest,
                        name: "Everything else",
                        value: Format.percent(moment?.values.last ?? max(0, total - busiest.reduce(0) { $0 + $1.share }))
                    )
                }
            }
            .padding(.vertical, 10)

            OverviewRow(section: .memory, state: state) {
                if let memory = monitors.memory.current {
                    SplitBar(parts: memoryParts(memory, names: names))
                } else { Color.clear }
            } value: {
                if let memory = monitors.memory.current {
                    Text(Format.memory(memory.used)).fontWeight(.semibold)
                    Text("of \(Format.memory(memory.total))").foregroundStyle(Theme.inkSoft)
                } else { Text("—") }
            }
            OverviewRow(section: .gpu, state: state) {
                Sparkline(series: [(monitors.gpu.usage.points(last: 60), Theme.load2)], duration: 60, top: 100)
            } value: {
                Text(monitors.gpu.current.map { Format.percent($0.usage) } ?? "—").font(.system(size: 13, weight: .semibold))
            }
            OverviewRow(section: .network, state: state) {
                Sparkline(series: [
                    (monitors.network.download.points(last: 60), Theme.load1),
                    (monitors.network.upload.points(last: 60), Theme.load3)
                ], duration: 60, floor: 20_000)
            } value: {
                if let network = monitors.network.current {
                    SpeedText(arrow: "↓", color: Theme.load1, rate: network.downloadSpeed)
                    SpeedText(arrow: "↑", color: Theme.load3, rate: network.uploadSpeed)
                } else { Text("—") }
            }
            OverviewRow(section: .disk, state: state) {
                Sparkline(series: [
                    (monitors.disk.reading.points(last: 60), Theme.load1),
                    (monitors.disk.writing.points(last: 60), Theme.load3)
                ], duration: 60, floor: 1_000_000)
            } value: {
                if let disk = monitors.disk.current {
                    Text("Read \(Format.rate(disk.readSpeed))")
                    Text("Write \(Format.rate(disk.writeSpeed))")
                } else { Text("—") }
            }

            if !facts.isEmpty { FactRow(facts: facts) }
        }
    }

    private var facts: [Fact] {
        var facts: [Fact] = []
        if let temperature = monitors.gpu.sensors.cpuTemperature {
            facts.append(Fact(value: Format.temperature(temperature), label: "CPU"))
        }
        if let disk = monitors.disk.current?.volumes.first {
            facts.append(Fact(value: Format.storage(disk.free), label: "free"))
        }
        if let battery = monitors.battery.current {
            let label = battery.isCharging ? "charging" : battery.timeRemaining.map { Format.duration($0) + " left" }
            facts.append(Fact(value: Format.percent(battery.chargePercent), label: label ?? "battery"))
        }
        return facts
    }

    /// The same apps in the same colours as in the graph, then the rest.
    private func memoryParts(_ memory: MemoryMetrics, names: [String]) -> [(part: Double, color: Color)] {
        let total = Double(max(memory.total, 1))
        var rest = Double(memory.used)
        var parts: [(part: Double, color: Color)] = []
        for (index, name) in names.enumerated() {
            let bytes = min(rest, Double(monitors.processes.apps.first { $0.name == name }?.memory ?? 0))
            rest -= bytes
            parts.append((bytes / total, LoadGraph.colors[index]))
        }
        return parts + [(rest / total, Theme.loadRest)]
    }
}

struct SpeedText: View {
    let arrow: String
    let color: Color
    let rate: Double

    var body: some View {
        Text("\(Text(arrow).foregroundStyle(color).bold()) \(Format.rate(rate))")
            .accessibilityLabel((arrow == "↓" ? "Download " : "Upload ") + Format.rate(rate))
    }
}

/// A reading that opens its own section.
struct OverviewRow<Graph: View, Value: View>: View {
    let section: PanelSection
    let state: PanelState
    @ViewBuilder let graph: Graph
    @ViewBuilder let value: Value
    @State private var isHovered = false

    var body: some View {
        Button { state.section = section } label: {
            HStack(spacing: 8) {
                Image(systemName: section.symbol)
                    .font(.system(size: 14))
                    .foregroundStyle(isHovered ? Theme.load1 : Theme.inkSoft)
                    .frame(width: 18)
                Text(section.rawValue).fontWeight(.semibold).fixedSize().frame(width: 56, alignment: .leading)
                graph.frame(maxWidth: .infinity).frame(height: 22)
                VStack(alignment: .trailing, spacing: 1) { value }
                    .font(.system(size: 12).monospacedDigit())
                    .lineLimit(1)
                    .fixedSize()
                    .frame(width: 100, alignment: .trailing)
            }
            .frame(height: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .lineAbove()
        .onHover { isHovered = $0 }
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Opens \(section.rawValue)")
    }
}
