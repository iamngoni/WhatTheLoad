//
//  WhatTheLoad
//  GPUSection.swift
//
//  Created by Ngonidzashe Mangudya on 02/01/2027.
//  Copyright (c) 2027 Codecraft Solutions.
//

import SwiftUI

struct GPUSection: View {
    let monitors: MonitorCoordinator
    let state: PanelState

    var body: some View {
        let gpu = monitors.gpu.current
        let points = monitors.gpu.usage.points(last: state.range.duration)

        VStack(alignment: .leading, spacing: 0) {
            SectionHead(answer: Answers.gpu(gpu?.usage)) {
                Text(gpu.map { "GPU \(Format.percent($0.usage)) now" } ?? "")
            } control: { RangePicker(range: Bindable(state).range) }

            AreaGraph(
                title: "Graphics load",
                series: [GraphSeries(name: "GPU", points: points, color: Theme.load2)],
                duration: state.range.duration,
                scale: GraphScale(highest: points.map(\.value).max() ?? 0, atLeast: 20, limit: 100),
                format: Format.percent
            )
            .padding(.bottom, 10)

            if !facts.isEmpty { FactRow(facts: facts) }

            if let gpu, gpu.rendering != nil || gpu.tiling != nil {
                BlockTitle("What it is doing")
                if let rendering = gpu.rendering {
                    RankedRow(name: "Drawing", value: Format.percent(rendering), part: rendering / 100, color: Theme.load2)
                }
                if let tiling = gpu.tiling {
                    RankedRow(name: "Sorting shapes", value: Format.percent(tiling), part: tiling / 100, color: Theme.load2)
                }
            }
            SmallNote("Temperature and details depend on your Mac. Anything it doesn’t report is left out.").padding(.top, 10)
        }
    }

    private var facts: [Fact] {
        var facts: [Fact] = []
        if let temperature = monitors.gpu.sensors.gpuTemperature {
            facts.append(Fact(value: Format.temperature(temperature), label: "Temperature"))
        }
        if let memory = monitors.gpu.current?.memoryInUse {
            facts.append(Fact(value: Format.memory(memory), label: "Memory in use"))
        }
        return facts
    }
}
