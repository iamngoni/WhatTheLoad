//
//  WhatTheLoad
//  CPUSection.swift
//
//  Created by Ngonidzashe Mangudya on 02/01/2027.
//  Copyright (c) 2027 Codecraft Solutions.
//

import SwiftUI

struct CPUSection: View {
    let monitors: MonitorCoordinator
    let state: PanelState

    var body: some View {
        let cpu = monitors.cpu.current
        let cores = cpu?.perCoreUsage ?? []
        let points = monitors.cpu.usage.points(last: state.range.duration)
        let busiest = monitors.processes.load.busiest(5).filter { $0.share >= 0.1 }

        VStack(alignment: .leading, spacing: 0) {
            SectionHead(answer: cores.isEmpty ? "Taking the first readings" : Answers.cpu(cores: cores, isThrottled: cpu?.isThrottled ?? false)) {
                Text(cpu.map { "CPU \(Format.percent($0.totalUsage)) now" } ?? "This takes a few seconds")
            } control: { RangePicker(range: Bindable(state).range) }

            AreaGraph(
                title: "CPU load",
                series: [GraphSeries(name: "CPU", points: points, color: Theme.load1)],
                duration: state.range.duration,
                scale: GraphScale(highest: points.map(\.value).max() ?? 0, atLeast: 20, limit: 100),
                format: Format.percent
            )
            .padding(.bottom, 10)

            if !cores.isEmpty {
                BlockTitle("Cores", note: "Busiest first")
                CoreBars(cores: cores).padding(.bottom, 12)
                FactRow(facts: facts)
            }

            BlockTitle("Busiest apps", note: "Share of the whole Mac")
            if busiest.isEmpty { SmallNote("Nothing is using much right now.") }
            ForEach(Array(busiest.enumerated()), id: \.element.name) { index, app in
                Button { state.showApp(app.name) } label: {
                    RankedRow(
                        name: app.name,
                        value: Format.percent(app.share),
                        part: app.share / max(busiest[0].share, 1),
                        color: index < LoadGraph.colors.count ? LoadGraph.colors[index] : Theme.loadRest
                    )
                }
                .buttonStyle(.plain)
                .help("Show in Processes")
            }
        }
    }

    private var facts: [Fact] {
        var facts: [Fact] = []
        if let temperature = monitors.gpu.sensors.cpuTemperature {
            facts.append(Fact(value: Format.temperature(temperature), label: "Temperature"))
        }
        if let power = monitors.gpu.sensors.systemPower {
            facts.append(Fact(value: Format.watts(power), label: "Whole Mac"))
        }
        let isSlow = monitors.cpu.current?.isThrottled ?? false
        facts.append(Fact(value: isSlow ? "Yes" : "No", label: "Slowed down", color: isSlow ? Theme.warn : Theme.ink))
        return facts
    }
}

/// A bar for each core, with performance and efficiency cores apart.
struct CoreBars: View {
    let cores: [Double]
    var topology = CPUTopology.current

    private var groups: [(name: String, cores: [(number: Int, usage: Double)])] {
        func pick(_ numbers: [Int]) -> [(number: Int, usage: Double)] {
            numbers.filter { $0 < cores.count }.map { ($0 + 1, cores[$0]) }.sorted { $0.usage > $1.usage }
        }
        let performance = pick(topology.performance), efficiency = pick(topology.efficiency)
        guard !performance.isEmpty, !efficiency.isEmpty, performance.count + efficiency.count == cores.count else {
            return [("\(cores.count) cores", pick(Array(cores.indices)))]
        }
        return [("\(performance.count) performance", performance), ("\(efficiency.count) efficiency", efficiency)]
    }

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            ForEach(groups, id: \.name) { group in
                VStack(alignment: .leading, spacing: 6) {
                    HStack(alignment: .bottom, spacing: 4) {
                        ForEach(Array(group.cores.enumerated()), id: \.offset) { _, core in
                            ZStack(alignment: .bottom) {
                                Theme.line
                                (core.usage >= 70 ? Theme.load1 : Theme.loadRest).frame(height: 64 * min(max(core.usage / 100, 0), 1))
                            }
                            .frame(minWidth: 3, maxWidth: .infinity)
                            .frame(height: 64)
                            .clipShape(RoundedRectangle(cornerRadius: 3))
                            .help("Core \(core.number): \(Format.percent(core.usage))")
                            .accessibilityElement()
                            .accessibilityLabel("Core \(core.number)")
                            .accessibilityValue(Format.percent(core.usage))
                        }
                    }
                    Text(group.name).font(.system(size: 12)).foregroundStyle(Theme.inkSoft).lineLimit(1).fixedSize()
                }
                .layoutPriority(Double(group.cores.count))
                .frame(maxWidth: groups.count > 1 && group.cores.count <= 4 ? 74 : .infinity)
            }
        }
    }
}
