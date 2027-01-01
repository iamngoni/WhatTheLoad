//
//  WhatTheLoad
//  GraphDrawing.swift
//
//  Created by Ngonidzashe Mangudya on 02/01/2027.
//  Copyright (c) 2027 Codecraft Solutions.
//

import SwiftUI

/// What all graphs draw the same way.
enum GraphDrawing {
    static func x(_ date: Date, duration: TimeInterval, now: Date, width: CGFloat) -> CGFloat {
        width * CGFloat(1 - now.timeIntervalSince(date) / duration)
    }

    static func line(_ points: [(Date, Double)], duration: TimeInterval, now: Date, top: Double, size: CGSize) -> Path {
        var path = Path()
        for (index, point) in points.enumerated() {
            let place = CGPoint(
                x: x(point.0, duration: duration, now: now, width: size.width),
                y: size.height * CGFloat(1 - min(point.1 / max(top, .leastNonzeroMagnitude), 1))
            )
            if index == 0 { path.move(to: place) } else { path.addLine(to: place) }
        }
        return path
    }

    static func grid(_ scale: GraphScale, in context: GraphicsContext, size: CGSize) {
        for mark in scale.marks + [0] {
            let y = min(size.height * CGFloat(1 - mark / scale.top), size.height - 0.5)
            context.stroke(Path { $0.move(to: CGPoint(x: 0, y: y)); $0.addLine(to: CGPoint(x: size.width, y: y)) }, with: .color(Theme.line))
        }
    }

    static func labels(_ scale: GraphScale, format: (Double) -> String, in context: GraphicsContext, size: CGSize) {
        for mark in scale.marks {
            let y = size.height * CGFloat(1 - mark / scale.top)
            let text = context.resolve(Text(format(mark)).font(.system(size: 10).monospacedDigit()).foregroundStyle(Theme.ink))
            let bounds = text.measure(in: size)
            let frame = CGRect(x: 0, y: y - bounds.height - 1, width: bounds.width + 4, height: bounds.height)
            context.fill(Path(roundedRect: frame, cornerRadius: 2), with: .color(Theme.ground.opacity(0.85)))
            context.draw(text, at: CGPoint(x: 0, y: frame.minY), anchor: .topLeading)
        }
    }

    static func marker(at date: Date, duration: TimeInterval, now: Date, in context: GraphicsContext, size: CGSize) {
        let x = min(max(x(date, duration: duration, now: now, width: size.width), 0.5), size.width - 0.5)
        context.stroke(Path { $0.move(to: CGPoint(x: x, y: 0)); $0.addLine(to: CGPoint(x: x, y: size.height)) }, with: .color(Theme.ink), lineWidth: 1)
    }
}
