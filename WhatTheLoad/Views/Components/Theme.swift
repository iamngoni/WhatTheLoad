//
//  WhatTheLoad
//  Theme.swift
//
//  Created by Ngonidzashe Mangudya on 02/01/2027.
//  Copyright (c) 2027 Codecraft Solutions.
//

import AppKit
import SwiftUI

/// The colours of the design, for light and dark.
enum Theme {
    static let ground = color(light: 0xF9FBFB, dark: 0x171B1F)
    static let rail = color(light: 0xEDF2F3, dark: 0x111417)
    static let ink = color(light: 0x152025, dark: 0xF1F5F5)
    static let inkSoft = color(light: 0x55646B, dark: 0x9AA7AD)
    static let line = color(light: 0xDCE4E6, dark: 0x2A3136)
    static let selected = color(light: 0xD5E6F2, dark: 0x26343C)

    static let load1NS = dynamic(light: 0x0A74E0, dark: 0x1C8DFF)
    static let load3NS = dynamic(light: 0x1E9E52, dark: 0x33CC70)
    static let load1 = Color(nsColor: load1NS)
    static let load2 = color(light: 0x158D9B, dark: 0x1FA9B8)
    static let load3 = Color(nsColor: load3NS)
    static let loadRest = color(light: 0xA3B0B6, dark: 0x56646C)

    static let good = color(light: 0x177A3F, dark: 0x33CC70)
    static let warn = color(light: 0x955300, dark: 0xFFB257)
    static let bad = color(light: 0xBC3027, dark: 0xFF8A80)

    static let panelSize = CGSize(width: 344, height: 565)

    private static func color(light: UInt32, dark: UInt32) -> Color {
        Color(nsColor: dynamic(light: light, dark: dark))
    }

    private static func dynamic(light: UInt32, dark: UInt32) -> NSColor {
        NSColor(name: nil) { appearance in
            let value = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
            return NSColor(
                srgbRed: CGFloat(value >> 16 & 0xFF) / 255,
                green: CGFloat(value >> 8 & 0xFF) / 255,
                blue: CGFloat(value & 0xFF) / 255,
                alpha: 1
            )
        }
    }
}
