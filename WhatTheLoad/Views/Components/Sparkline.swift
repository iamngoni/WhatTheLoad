//
//  WhatTheLoad
//  Sparkline.swift
//
//  Created by Ngonidzashe Mangudya on 02/01/2027.
//  Copyright (c) 2027 Codecraft Solutions.
//

import SwiftUI

/// A small line without a scale, for the shape of things.
struct Sparkline: View {
    let series: [(points: [SamplePoint], color: Color)]
    let duration: TimeInterval
    var top: Double?
    var floor: Double = 1

    var body: some View {
        Canvas { context, size in
            let now = series.compactMap(\.points.last?.date).max() ?? Date()
            let highest = top ?? max(series.flatMap(\.points).map(\.value).max() ?? 0, floor)
            let inner = CGSize(width: size.width, height: size.height - 4)
            context.translateBy(x: 0, y: 2)
            for line in series.reversed() where line.points.count > 1 {
                let path = GraphDrawing.line(line.points.map { ($0.date, $0.value) }, duration: duration, now: now, top: highest, size: inner)
                context.stroke(path, with: .color(line.color), style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))
            }
        }
        .accessibilityHidden(true)
    }
}
