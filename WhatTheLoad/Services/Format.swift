//
//  WhatTheLoad
//  Format.swift
//
//  Created by Ngonidzashe Mangudya on 02/01/2027.
//  Copyright (c) 2027 Codecraft Solutions.
//

import Foundation

/// Numbers the way the app writes them.
nonisolated enum Format {
    static func percent(_ value: Double) -> String {
        value > 0 && value < 1 ? "<1%" : String(format: "%.0f%%", value)
    }

    static func rate(_ bytesPerSecond: Double) -> String {
        decimal(max(0, bytesPerSecond), smallest: 1) + "/s"
    }

    /// Storage counts in thousands, as Finder does.
    static func storage(_ bytes: UInt64) -> String {
        decimal(Double(bytes), smallest: 1)
    }

    /// Memory counts in steps of 1,024, as About This Mac does.
    static func memory(_ bytes: UInt64) -> String {
        let gigabytes = Double(bytes) / 1_073_741_824
        if gigabytes >= 1 { return trimmed(gigabytes) + " GB" }
        return String(format: "%.0f MB", Double(bytes) / 1_048_576)
    }

    static func milliseconds(_ value: Double) -> String {
        value < 1 ? "<1 ms" : String(format: "%.0f ms", value)
    }

    static func temperature(_ value: Double) -> String { String(format: "%.0f °C", value) }

    static func watts(_ value: Double) -> String { String(format: "%.1f W", value) }

    /// "3 h 10 min", "45 min", "2 d 4 h".
    static func duration(_ seconds: TimeInterval) -> String {
        let minutes = max(0, Int((seconds / 60).rounded()))
        if minutes < 60 { return "\(minutes) min" }
        let hours = minutes / 60
        if hours >= 24 { return hours % 24 == 0 ? "\(hours / 24) d" : "\(hours / 24) d \(hours % 24) h" }
        return minutes % 60 == 0 ? "\(hours) h" : "\(hours) h \(minutes % 60) min"
    }

    static func ago(_ date: Date, now: Date = Date()) -> String {
        let seconds = now.timeIntervalSince(date)
        if seconds < 2 { return "now" }
        if seconds < 90 { return "\(Int(seconds)) s ago" }
        return duration(seconds) + " ago"
    }

    /// "3 hours 10 minutes", for sentences.
    static func spokenDuration(_ seconds: TimeInterval) -> String {
        let minutes = max(1, Int((seconds / 60).rounded()))
        func part(_ count: Int, _ unit: String) -> String { "\(count) \(unit)\(count == 1 ? "" : "s")" }
        let hours = minutes / 60
        if hours == 0 { return part(minutes, "minute") }
        return minutes % 60 == 0 ? part(hours, "hour") : part(hours, "hour") + " " + part(minutes % 60, "minute")
    }

    static func path(_ path: String) -> String {
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        return path.hasPrefix(home) ? "~" + path.dropFirst(home.count) : path
    }

    private static func decimal(_ value: Double, smallest: Int) -> String {
        let units = ["bytes", "KB", "MB", "GB", "TB"]
        var value = value, unit = 0
        while unit < smallest || (value >= 999.5 && unit < units.count - 1) {
            value /= 1000
            unit += 1
        }
        return (unit == 1 ? String(format: "%.0f", value) : trimmed(value)) + " " + units[unit]
    }

    /// One decimal below 100, and none when it would be a zero.
    private static func trimmed(_ value: Double) -> String {
        let text = String(format: value < 99.95 ? "%.1f" : "%.0f", value)
        return text.hasSuffix(".0") ? String(text.dropLast(2)) : text
    }
}
