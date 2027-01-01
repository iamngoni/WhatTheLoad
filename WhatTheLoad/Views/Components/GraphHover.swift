//
//  WhatTheLoad
//  GraphHover.swift
//
//  Created by Ngonidzashe Mangudya on 02/01/2027.
//  Copyright (c) 2027 Codecraft Solutions.
//

import SwiftUI

/// Picks a moment in a graph with the pointer or the arrow keys.
struct GraphHover: ViewModifier {
    let dates: [Date]
    let duration: TimeInterval
    let now: Date
    @Binding var picked: Date?
    @FocusState private var isFocused: Bool

    func body(content: Content) -> some View {
        GeometryReader { geometry in
            content
                .contentShape(Rectangle())
                .onContinuousHover { phase in
                    switch phase {
                    case .active(let point): pick(at: point.x / max(geometry.size.width, 1))
                    case .ended: picked = nil
                    }
                }
        }
        .focusable()
        .focused($isFocused)
        .focusEffectDisabled()
        .overlay {
            if isFocused { RoundedRectangle(cornerRadius: 4).stroke(Theme.load1, lineWidth: 1.5) }
        }
        .onMoveCommand { direction in
            switch direction {
            case .left: step(-1)
            case .right: step(1)
            default: break
            }
        }
        .onExitCommand { if picked != nil { picked = nil } }
        .onChange(of: isFocused) { _, focused in if !focused { picked = nil } }
    }

    private func pick(at part: Double) {
        let moment = now.addingTimeInterval(-duration * (1 - part))
        picked = dates.min { abs($0.timeIntervalSince(moment)) < abs($1.timeIntervalSince(moment)) }
    }

    private func step(_ offset: Int) {
        guard !dates.isEmpty else { return }
        let current = picked.flatMap { date in dates.lastIndex { $0 <= date } } ?? dates.count - 1
        picked = dates[min(max(current + offset, 0), dates.count - 1)]
    }
}
