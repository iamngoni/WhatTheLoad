//
//  WhatTheLoad
//  BatterySection.swift
//
//  Created by Ngonidzashe Mangudya on 02/01/2027.
//  Copyright (c) 2027 Codecraft Solutions.
//

import SwiftUI

struct BatterySection: View {
    let monitors: MonitorCoordinator
    let historyStore: HistoryStore
    @ObservedObject private var settings = AppSettings.shared
    @State private var range = TimelineRange.last24h

    var body: some View {
        if let battery = monitors.battery.current {
            content(battery)
        } else {
            SectionHead(answer: "This Mac has no battery", detail: "It always runs on power")
        }
    }

    private func content(_ battery: BatteryMetrics) -> some View {
        let samples = historyStore.snapshots(in: range).reversed().compactMap { snapshot in
            snapshot.batteryPercent.map { SamplePoint(date: snapshot.timestamp, value: $0) }
        }

        return VStack(alignment: .leading, spacing: 0) {
            SectionHead(answer: Answers.battery(battery)) {
                Text("\(Format.percent(battery.chargePercent)), \(battery.powerSource == .ac ? "plugged in" : "on battery")")
            } control: {
                ChoiceRow(label: "Time shown", values: TimelineRange.allCases, name: \.rawValue, selection: $range)
            }

            AreaGraph(
                title: "Charge",
                series: [GraphSeries(name: "Charge", points: SampleHistory(samples: samples).points(last: range.duration, buckets: 96), color: Theme.load3)],
                duration: range.duration,
                scale: .percent,
                format: Format.percent
            )
            .padding(.bottom, 10)

            if !facts(battery).isEmpty { FactRow(facts: facts(battery)) }

            if battery.health != nil || battery.cycleCount != nil {
                BlockTitle(title: "Battery health") {
                    if let health = battery.health {
                        Text(health >= 80 ? "Good" : "Worn").fontWeight(.semibold).foregroundStyle(health >= 80 ? Theme.good : Theme.warn)
                    }
                }
                if let health = battery.health { ValueRow(label: "Holds, compared with new", value: Format.percent(health)) }
                if let cycles = battery.cycleCount { ValueRow(label: "Times charged (cycles)", value: cycles.formatted()) }
            }

            BlockTitle(title: "Save power") {
                if settings.powerSaveModeActive { Text("On now").fontWeight(.semibold).foregroundStyle(Theme.warn) }
            }
            .padding(.top, 8)
            SwitchRow("Check less often when low", isOn: $settings.batteryAutomationEnabled)
            SmallNote("Starts at \(Format.percent(settings.batteryAutomationThreshold)) and stops when you plug in.")
            Button("Open Battery Settings") { SystemSettings.open(.battery) }
                .buttonStyle(PanelButtonStyle(fills: true))
                .padding(.top, 10)
        }
    }

    private func facts(_ battery: BatteryMetrics) -> [Fact] {
        var facts: [Fact] = []
        if let watts = battery.powerDraw, watts > 0 {
            facts.append(Fact(value: Format.watts(watts), label: battery.isCharging ? "Charging with" : "Using now"))
        }
        if let temperature = battery.temperature ?? monitors.gpu.sensors.batteryTemperature {
            facts.append(Fact(value: Format.temperature(temperature), label: "Temperature"))
        }
        return facts
    }
}
