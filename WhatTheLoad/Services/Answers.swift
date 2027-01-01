//
//  WhatTheLoad
//  Answers.swift
//
//  Created by Ngonidzashe Mangudya on 02/01/2027.
//  Copyright (c) 2027 Codecraft Solutions.
//

import Foundation

/// The sentence at the top of each section: what the numbers below it mean.
enum Answers {
    static func overview(total: Double?, busiest: (name: String, share: Double)?) -> String {
        guard let total, let busiest else { return "Taking the first readings" }
        if total < 15 { return "Your Mac is taking it easy" }
        switch busiest.share / max(total, 0.1) {
        case 0.6...: return "\(busiest.name) is doing most of the work right now"
        case 0.4..<0.6: return "\(busiest.name) is behind half of the load right now"
        case 0.2..<0.4: return "\(busiest.name) is using the most CPU right now"
        default: return "The load is spread over many apps"
        }
    }

    static func cpu(cores: [Double], isThrottled: Bool) -> String {
        if isThrottled { return "Your Mac is slowing down to cool off" }
        let busy = cores.filter { $0 >= 70 }.count
        switch busy {
        case 0: return "All \(cores.count) cores have room to spare"
        case cores.count: return "All \(cores.count) cores are working hard"
        case 1: return "One of your \(cores.count) cores is working hard"
        default: return "\(spelled(busy)) of your \(cores.count) cores are working hard"
        }
    }

    static func gpu(_ usage: Double?) -> String {
        guard let usage else { return "This Mac doesn’t report its graphics load" }
        switch usage {
        case ..<50: return "The graphics chip has plenty of room"
        case ..<85: return "The graphics chip is busy"
        default: return "The graphics chip is working flat out"
        }
    }

    static func memory(_ metrics: MemoryMetrics) -> String {
        switch metrics.pressure {
        case .normal: return "Memory is fine, with \(Format.memory(metrics.free)) to spare"
        case .warning: return "Memory is getting tight"
        case .critical: return "Memory is full. Close an app you don’t need"
        }
    }

    static func network(download: Double, upload: Double, incident: NetworkIncident?, isConnected: Bool) -> String {
        if let incident { return incident.title }
        if !isConnected { return "This Mac isn’t connected to a network" }
        if max(download, upload) < 50_000 { return "The network is quiet" }
        return download >= upload
            ? "Downloading at \(spokenRate(download))"
            : "Uploading at \(spokenRate(upload))"
    }

    static func wifi(_ metrics: WiFiMetrics) -> String {
        if let incident = metrics.incident { return incident.title }
        switch metrics.signalStrength ?? -50 {
        case (-60)...: return "Wi-Fi is strong and steady"
        case -75 ..< -60: return "Wi-Fi works, but closer to the router is better"
        default: return "Wi-Fi is weak here"
        }
    }

    static func disk(free: UInt64, total: UInt64, cleanable: UInt64) -> String {
        if total > 0, Double(free) / Double(total) < 0.1 {
            return cleanable >= 1_000_000_000 ? "Your disk is nearly full, but \(Format.storage(cleanable)) can go" : "Your disk is nearly full"
        }
        if cleanable >= 1_000_000_000 { return "You can free up \(Format.storage(cleanable))" }
        return "Your disk has \(Format.storage(free)) free"
    }

    static func timeline(problems: Int, range: TimelineRange) -> String {
        let period = range == .last24h ? "today" : "this week"
        switch problems {
        case 0: return "Nothing needed a look \(period)"
        case 1: return "One thing needed a look \(period)"
        default: return "\(spelled(problems)) things needed a look \(period)"
        }
    }

    static func battery(_ metrics: BatteryMetrics) -> String {
        if metrics.isCharging {
            return metrics.timeRemaining.map { "Full in about \(Format.spokenDuration($0))" } ?? "Charging"
        }
        if metrics.powerSource == .ac {
            return metrics.chargePercent >= 99 ? "Fully charged" : "Plugged in, not charging"
        }
        return metrics.timeRemaining.map { "About \(Format.spokenDuration($0)) left" } ?? "Working out the time left"
    }

    private static func spokenRate(_ rate: Double) -> String {
        Format.rate(rate).replacingOccurrences(of: "/s", with: " a second")
    }

    private static func spelled(_ number: Int) -> String {
        let words = ["Zero", "One", "Two", "Three", "Four", "Five", "Six", "Seven", "Eight", "Nine", "Ten"]
        return number < words.count ? words[number] : "\(number)"
    }
}
