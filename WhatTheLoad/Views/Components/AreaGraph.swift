//
//  WhatTheLoad
//  AreaGraph.swift
//
//  Created by Ngonidzashe Mangudya on 02/01/2027.
//  Copyright (c) 2027 Codecraft Solutions.
//

import SwiftUI

struct GraphSeries {
    let name: String
    let points: [SamplePoint]
    let color: Color
    var isFilled = true
}

/// One filled line, or several, over the last minutes or hours.
struct AreaGraph: View {
    let title: String
    let series: [GraphSeries]
    let duration: TimeInterval
    let scale: GraphScale
    let format: (Double) -> String
    var height: CGFloat = 118
    @State private var picked: Date?

    var body: some View {
        let now = series.compactMap(\.points.last?.date).max() ?? Date()
        ZStack(alignment: .topLeading) {
            Canvas { context, size in
                GraphDrawing.grid(scale, in: context, size: size)
                for line in series where line.points.count > 1 {
                    let path = GraphDrawing.line(line.points.map { ($0.date, $0.value) }, duration: duration, now: now, top: scale.top, size: size)
                    if line.isFilled {
                        var area = path
                        area.addLine(to: CGPoint(x: path.currentPoint?.x ?? size.width, y: size.height))
                        area.addLine(to: CGPoint(x: GraphDrawing.x(line.points[0].date, duration: duration, now: now, width: size.width), y: size.height))
                        area.closeSubpath()
                        context.fill(area, with: .color(line.color.opacity(0.2)))
                    }
                    context.stroke(path, with: .color(line.color), style: StrokeStyle(lineWidth: 2, lineJoin: .round))
                }
                GraphDrawing.labels(scale, format: format, in: context, size: size)
                if let picked {
                    GraphDrawing.marker(at: picked, duration: duration, now: now, in: context, size: size)
                }
            }
            .modifier(GraphHover(dates: series.first?.points.map(\.date) ?? [], duration: duration, now: now, picked: $picked))

            if let picked { readout(at: picked, now: now) }
        }
        .frame(height: height)
        .accessibilityElement()
        .accessibilityLabel(title)
        .accessibilityValue(summary)
    }

    private func readout(at date: Date, now: Date) -> some View {
        HStack(spacing: 8) {
            ForEach(Array(series.enumerated()), id: \.offset) { _, line in
                if let value = line.points.min(by: { abs($0.date.timeIntervalSince(date)) < abs($1.date.timeIntervalSince(date)) })?.value {
                    Text(format(value)).foregroundStyle(series.count > 1 ? line.color : Theme.ink).fontWeight(.semibold)
                }
            }
            Text(duration > 7200 ? date.formatted(date: .omitted, time: .shortened) : Format.ago(date, now: now))
                .foregroundStyle(Theme.inkSoft)
        }
        .font(.system(size: 11).monospacedDigit())
        .padding(.horizontal, 6)
        .padding(.vertical, 2)
        .background(Theme.ground, in: RoundedRectangle(cornerRadius: 4))
        .frame(maxWidth: .infinity, alignment: .trailing)
        .allowsHitTesting(false)
    }

    private var summary: String {
        series.compactMap { line in
            guard let last = line.points.last?.value, let highest = line.points.map(\.value).max() else { return nil }
            return "\(line.name) \(format(last)), highest \(format(highest))"
        }
        .joined(separator: ". ")
    }
}
