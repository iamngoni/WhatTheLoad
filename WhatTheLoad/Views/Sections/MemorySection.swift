//
//  WhatTheLoad
//  MemorySection.swift
//
//  Created by Ngonidzashe Mangudya on 02/01/2027.
//  Copyright (c) 2027 Codecraft Solutions.
//

import SwiftUI

struct MemorySection: View {
    let monitors: MonitorCoordinator
    let state: PanelState

    var body: some View {
        if let memory = monitors.memory.current {
            content(memory)
        } else {
            SectionHead(answer: "Taking the first readings", detail: "This takes a few seconds")
        }
    }

    private func content(_ memory: MemoryMetrics) -> some View {
        let gigabyte = 1_073_741_824.0
        let total = Double(memory.total) / gigabyte
        let points = monitors.memory.usage.points(last: state.range.duration).map {
            SamplePoint(date: $0.date, value: $0.value / gigabyte)
        }
        let largest = monitors.processes.apps.sorted { $0.memory > $1.memory }.prefix(5)

        return VStack(alignment: .leading, spacing: 0) {
            SectionHead(answer: Answers.memory(memory)) {
                Text("\(Format.memory(memory.used)) of \(Format.memory(memory.total)) in use")
            } control: { RangePicker(range: Bindable(state).range) }

            AreaGraph(
                title: "Memory in use",
                series: [GraphSeries(name: "Memory", points: points, color: Theme.load1)],
                duration: state.range.duration,
                scale: GraphScale(fixed: total * 1.2, marks: [total / 2, total]),
                format: { Format.memory(UInt64(max(0, $0) * gigabyte)) }
            )
            .padding(.bottom, 12)

            SplitBar(parts: [
                (Double(memory.apps) / Double(memory.total), Theme.load1),
                (Double(memory.wired) / Double(memory.total), Theme.load2),
                (Double(memory.compressed) / Double(memory.total), Theme.load3)
            ], height: 12)

            VStack(spacing: 0) {
                KeyRow(color: Theme.load1, name: "Apps", value: Format.memory(memory.apps))
                KeyRow(color: Theme.load2, name: "Kept for macOS", note: "wired", value: Format.memory(memory.wired))
                KeyRow(color: Theme.load3, name: "Squeezed", note: "compressed", value: Format.memory(memory.compressed))
                KeyRow(color: Theme.line, name: "Free", value: Format.memory(memory.free))
            }
            .padding(.vertical, 8)

            FactRow(facts: [
                Fact(value: memory.pressure.description, label: "Pressure", color: pressureColor(memory.pressure)),
                Fact(value: Format.memory(memory.swapUsed), label: "Moved to disk (swap)")
            ])

            BlockTitle("Apps using the most")
            ForEach(largest) { app in
                Button { state.showApp(app.name) } label: {
                    RankedRow(name: app.name, value: Format.memory(app.memory), part: Double(app.memory) / Double(max(largest[0].memory, 1)))
                }
                .buttonStyle(.plain)
                .help("Show in Processes")
            }
        }
    }

    private func pressureColor(_ pressure: MemoryPressure) -> Color {
        switch pressure {
        case .normal: Theme.good
        case .warning: Theme.warn
        case .critical: Theme.bad
        }
    }
}
