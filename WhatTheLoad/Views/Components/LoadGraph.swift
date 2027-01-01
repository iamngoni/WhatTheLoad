//
//  WhatTheLoad
//  LoadGraph.swift
//
//  Created by Ngonidzashe Mangudya on 02/01/2027.
//  Copyright (c) 2027 Codecraft Solutions.
//

import SwiftUI

/// CPU load with a layer for each app, the busiest on top.
struct LoadGraph: View {
    static let colors = [Theme.load1, Theme.load2, Theme.load3]

    let points: [AppLoadPoint]
    let duration: TimeInterval
    @Binding var picked: Date?

    var body: some View {
        let now = points.last?.date ?? Date()
        let scale = GraphScale(highest: points.map(\.total).max() ?? 0, atLeast: 20, limit: 100)
        Canvas { context, size in
            GraphDrawing.grid(scale, in: context, size: size)
            if points.count > 1 {
                let layers = points[0].values.count
                var base = [Double](repeating: 0, count: points.count)
                for layer in (0..<layers).reversed() {
                    let upper = zip(base, points).map { $0 + $1.values[layer] }
                    var path = GraphDrawing.line(zip(points, upper).map { ($0.date, $1) }, duration: duration, now: now, top: scale.top, size: size)
                    for (point, value) in zip(points, base).reversed() {
                        path.addLine(to: CGPoint(
                            x: GraphDrawing.x(point.date, duration: duration, now: now, width: size.width),
                            y: size.height * CGFloat(1 - min(value / scale.top, 1))
                        ))
                    }
                    path.closeSubpath()
                    let color = layer < layers - 1 ? Self.colors[layer % Self.colors.count] : Theme.loadRest
                    context.fill(path, with: .color(color))
                    context.stroke(path, with: .color(Theme.ground), lineWidth: 1)
                    base = upper
                }
            }
            GraphDrawing.labels(scale, format: Format.percent, in: context, size: size)
            if let picked { GraphDrawing.marker(at: picked, duration: duration, now: now, in: context, size: size) }
        }
        .modifier(GraphHover(dates: points.map(\.date), duration: duration, now: now, picked: $picked))
        .frame(height: 118)
        .accessibilityElement()
        .accessibilityLabel("CPU load by app")
        .accessibilityValue(points.last.map { Format.percent($0.total) } ?? "No readings yet")
    }
}
