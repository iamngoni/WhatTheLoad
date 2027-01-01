//
//  WhatTheLoad
//  TimelineSection.swift
//
//  Created by Ngonidzashe Mangudya on 02/01/2027.
//  Copyright (c) 2027 Codecraft Solutions.
//

import SwiftUI

struct TimelineSection: View {
    let monitors: MonitorCoordinator
    let historyStore: HistoryStore
    @State private var range = TimelineRange.last24h

    var body: some View {
        let events = historyStore.events(in: range)
        let snapshots = Array(historyStore.snapshots(in: range).reversed())
        let problems = events.filter { $0.severity != .info }.count

        VStack(alignment: .leading, spacing: 0) {
            SectionHead(answer: Answers.timeline(problems: problems, range: range)) {
                Text(range == .last24h ? "Last 24 hours" : "Last 7 days")
            } control: {
                ChoiceRow(label: "Time shown", values: TimelineRange.allCases, name: \.rawValue, selection: $range)
            }

            if snapshots.count > 1 {
                strip("CPU", snapshots, Theme.load1, top: 100, format: Format.percent, \.cpuUsage)
                strip("Memory", snapshots, Theme.load2, top: 100, format: Format.percent, \.memoryUsedPercent)
                strip("Download", snapshots, Theme.load1, format: Format.rate, \.networkDownload)
                strip("Upload", snapshots, Theme.load3, format: Format.rate, \.networkUpload)
                if snapshots.contains(where: { $0.batteryPercent != nil }) {
                    strip("Battery", snapshots, Theme.load3, top: 100, format: Format.percent, \.batteryPercent)
                }
                HStack {
                    Text(range == .last24h ? "Yesterday" : "7 days ago").padding(.leading, 70)
                    Spacer()
                    Text("Now").padding(.trailing, 82)
                }
                .font(.system(size: 12))
                .foregroundStyle(Theme.inkSoft)
                .frame(height: 24)
            } else {
                SmallNote("The first hours show here soon. A reading is kept every minute.").padding(.bottom, 10)
            }

            BlockTitle("What happened", note: events.count == 1 ? "1 event" : "\(events.count.formatted()) events")
            if events.isEmpty { SmallNote("Alerts, outages and cleanups show here.") }
            LazyVStack(spacing: 0) {
                ForEach(events.prefix(100)) { EventRow(event: $0, showsDay: range == .last7d) }
            }
        }
    }

    private func strip(
        _ name: String,
        _ snapshots: [MetricSnapshot],
        _ color: Color,
        top: Double? = nil,
        format: @escaping (Double) -> String,
        _ value: (MetricSnapshot) -> Double?
    ) -> some View {
        let samples = snapshots.compactMap { snapshot in value(snapshot).map { SamplePoint(date: snapshot.timestamp, value: $0) } }
        return TimelineStrip(
            name: name,
            points: SampleHistory(samples: samples).points(last: range.duration, buckets: 96),
            color: color,
            duration: range.duration,
            top: top,
            format: format
        )
    }
}

struct TimelineStrip: View {
    let name: String
    let points: [SamplePoint]
    let color: Color
    let duration: TimeInterval
    let top: Double?
    let format: (Double) -> String
    @State private var picked: Date?

    var body: some View {
        let now = points.last?.date ?? Date()
        let shown = picked.flatMap { date in points.first { $0.date == date } } ?? points.last
        HStack(spacing: 8) {
            Text(name).frame(width: 62, alignment: .leading)
            Sparkline(series: [(points, color)], duration: duration, top: top)
                .overlay {
                    if let picked {
                        Canvas { GraphDrawing.marker(at: picked, duration: duration, now: now, in: $0, size: $1) }
                    }
                }
                .modifier(GraphHover(dates: points.map(\.date), duration: duration, now: now, picked: $picked))
                .frame(height: 26)
            VStack(alignment: .trailing, spacing: 0) {
                Text(shown.map { format($0.value) } ?? "—").fontWeight(.semibold)
                if let picked {
                    Text(picked.formatted(duration > 90_000 ? .dateTime.weekday().hour().minute() : .dateTime.hour().minute()))
                        .font(.system(size: 10).monospacedDigit())
                        .foregroundStyle(Theme.inkSoft)
                }
            }
            .lineLimit(1)
            .frame(width: 74, alignment: .trailing)
        }
        .frame(height: 36)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(name)
        .accessibilityValue(shown.map { format($0.value) } ?? "No readings yet")
    }
}

struct EventRow: View {
    let event: TimelineEvent
    let showsDay: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Text(event.timestamp.formatted(showsDay ? .dateTime.weekday().hour().minute() : .dateTime.hour().minute()))
                .font(.system(size: 12).monospacedDigit())
                .foregroundStyle(Theme.inkSoft)
                .frame(width: showsDay ? 62 : 42, alignment: .leading)
            Image(systemName: symbol.name).font(.system(size: 13)).foregroundStyle(symbol.color).frame(width: 16)
            VStack(alignment: .leading, spacing: 1) {
                Text(event.title).fontWeight(.semibold)
                SmallNote(event.message)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 10)
        .lineAbove()
        .accessibilityElement(children: .combine)
    }

    private var symbol: (name: String, color: Color) {
        switch event.severity {
        case .critical: ("exclamationmark.octagon", Theme.bad)
        case .warning: ("exclamationmark.triangle", Theme.warn)
        case .info:
            switch event.category {
            case .network: ("checkmark", Theme.good)
            case .disk: ("trash", Theme.inkSoft)
            case .battery: ("battery.75percent", Theme.inkSoft)
            default: ("info.circle", Theme.inkSoft)
            }
        }
    }
}
