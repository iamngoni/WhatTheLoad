//
//  WhatTheLoad
//  GraphScale.swift
//
//  Created by Ngonidzashe Mangudya on 02/01/2027.
//  Copyright (c) 2027 Codecraft Solutions.
//

import Foundation

/// Two round lines to measure by, and a little room above the highest value.
struct GraphScale: Equatable {
    let top: Double
    let marks: [Double]

    init(highest: Double, atLeast minimum: Double, limit: Double? = nil) {
        let half = max(highest, minimum) / 2
        let magnitude = pow(10, floor(log10(max(half, .leastNonzeroMagnitude))))
        let step = [1, 2, 2.5, 5, 10].map { $0 * magnitude }.first { $0 * 1.0001 >= half } ?? half
        let capped = limit.map { min(step, $0 / 2) } ?? step
        marks = [capped, capped * 2]
        top = capped * 2 * 1.2
    }

    init(fixed top: Double, marks: [Double]) {
        self.top = top
        self.marks = marks
    }

    static let percent = GraphScale(fixed: 120, marks: [50, 100])
}
