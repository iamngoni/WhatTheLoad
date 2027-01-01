//
//  WhatTheLoad
//  ProcessSampler.swift
//
//  Created by Ngonidzashe Mangudya on 02/01/2027.
//  Copyright (c) 2027 Codecraft Solutions.
//

import Darwin
import Foundation

/// Turns two `ps` listings into CPU shares. Use it from one queue.
nonisolated final class ProcessSampler {
    struct Row: Equatable {
        let pid: Int32
        let memory: UInt64
        let cpuSeconds: Double
        let path: String
    }

    struct Sample {
        let metrics: ProcessMetrics
        let apps: [AppLoad]
        /// The whole Mac's load between the two listings. None for the first one.
        let total: Double?
    }

    private var previousSeconds: [Int32: Double] = [:]
    private var previousTicks: (busy: UInt64, all: UInt64)?
    private var previousDate: Date?
    private var appNames: [Int32: (path: String, name: String)] = [:]

    func sample() -> Sample? {
        guard let output = Self.run("/bin/ps", ["-Axo", "pid=,rss=,time=,comm="]) else { return nil }
        let now = Date()
        let rows = Self.parse(output)
        let ticks = Self.readTicks()
        defer {
            previousSeconds = Dictionary(rows.map { ($0.pid, $0.cpuSeconds) }, uniquingKeysWith: { $1 })
            previousTicks = ticks
            previousDate = now
            let alive = Set(rows.map(\.pid))
            appNames = appNames.filter { alive.contains($0.key) }
        }

        let elapsed = previousDate.map { now.timeIntervalSince($0) } ?? 0
        let cores = Double(max(1, ProcessInfo.processInfo.activeProcessorCount))
        var processes: [ProcessDetails] = []
        var apps: [String: (cpu: Double, memory: UInt64)] = [:]
        processes.reserveCapacity(rows.count)

        for row in rows {
            let cpu = Self.share(
                seconds: row.cpuSeconds,
                before: previousSeconds[row.pid],
                elapsed: elapsed,
                cores: cores
            )
            processes.append(ProcessDetails(
                id: row.pid,
                name: Self.processName(path: row.path),
                executablePath: row.path,
                cpuUsage: cpu,
                memoryUsage: row.memory
            ))
            let app = appName(for: row)
            apps[app, default: (0, 0)].cpu += cpu
            apps[app, default: (0, 0)].memory += row.memory
        }

        var total: Double?
        if let ticks, let previousTicks, ticks.all > previousTicks.all, ticks.busy >= previousTicks.busy {
            let measured = Double(ticks.busy - previousTicks.busy) / Double(ticks.all - previousTicks.all) * 100
            // The two clocks differ a little; the parts never add up to more than the whole.
            total = min(100, max(measured, processes.reduce(0) { $0 + $1.cpuUsage }))
        }

        return Sample(
            metrics: ProcessMetrics(timestamp: now, processes: processes),
            apps: apps.map { AppLoad(name: $0.key, cpu: $0.value.cpu, memory: $0.value.memory) },
            total: total
        )
    }

    /// Percent of the whole Mac. A process that wasn't there before did all its
    /// work since the last listing.
    static func share(seconds: Double, before: Double?, elapsed: Double, cores: Double) -> Double {
        guard elapsed > 0 else { return 0 }
        let previous = before.map { $0 <= seconds ? $0 : 0 } ?? 0
        return min(100, max(0, (seconds - previous) / (elapsed * cores) * 100))
    }

    static func parse(_ output: String) -> [Row] {
        output.split(separator: "\n").compactMap { line in
            let parts = line.split(separator: " ", maxSplits: 3, omittingEmptySubsequences: true)
            guard parts.count == 4, let pid = Int32(parts[0]), let kilobytes = UInt64(parts[1]),
                  let seconds = parseTime(parts[2]) else { return nil }
            return Row(
                pid: pid,
                memory: kilobytes * 1024,
                cpuSeconds: seconds,
                path: parts[3].trimmingCharacters(in: .whitespaces)
            )
        }
    }

    /// "6531:11.18" is minutes and seconds; longer times may have hours and days in front.
    static func parseTime(_ text: Substring) -> Double? {
        var days = 0.0
        var clock = text
        if let dash = text.firstIndex(of: "-") {
            guard let value = Double(text[..<dash]) else { return nil }
            days = value
            clock = text[text.index(after: dash)...]
        }
        var seconds = 0.0
        for part in clock.split(separator: ":") {
            guard let value = Double(part) else { return nil }
            seconds = seconds * 60 + value
        }
        return days * 86_400 + seconds
    }

    static func processName(path: String) -> String {
        let last = path.split(separator: "/").last.map(String.init) ?? path
        return last.hasPrefix("-") ? String(last.dropFirst()) : last
    }

    /// The outermost app in a path, so that helpers count for the app they belong to.
    static func enclosingApp(in path: String) -> String? {
        for part in path.split(separator: "/") where part.hasSuffix(".app") {
            return String(part.dropLast(4))
        }
        return nil
    }

    private func appName(for row: Row) -> String {
        if let known = appNames[row.pid], known.path == row.path { return known.name }
        let name = resolveAppName(for: row)
        appNames[row.pid] = (row.path, name)
        return name
    }

    private func resolveAppName(for row: Row) -> String {
        if let app = Self.enclosingApp(in: row.path) { return app }
        // Web pages and other system services run outside of the app that asked
        // for them. macOS knows which one that is.
        if row.path.hasPrefix("/System/"), let owner = Self.responsibleProcess(for: row.pid), owner != row.pid,
           let path = Self.executablePath(for: owner), let app = Self.enclosingApp(in: path) {
            return app
        }
        return Self.processName(path: row.path)
    }

    private typealias ResponsibleFunction = @convention(c) (pid_t) -> pid_t
    private static let responsible: ResponsibleFunction? = {
        guard let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "responsibility_get_pid_responsible_for_pid") else { return nil }
        return unsafeBitCast(symbol, to: ResponsibleFunction.self)
    }()

    private static func responsibleProcess(for pid: Int32) -> Int32? {
        guard let owner = responsible?(pid), owner > 0 else { return nil }
        return owner
    }

    static func executablePath(for pid: Int32) -> String? {
        var buffer = [CChar](repeating: 0, count: 4096)
        guard proc_pidpath(pid, &buffer, UInt32(buffer.count)) > 0 else { return nil }
        return String(cString: buffer)
    }

    private static func readTicks() -> (busy: UInt64, all: UInt64)? {
        var load = host_cpu_load_info()
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info>.stride / MemoryLayout<integer_t>.stride)
        let result = withUnsafeMutablePointer(to: &load) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics(mach_host_self(), HOST_CPU_LOAD_INFO, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }
        let (user, system, idle, nice) = load.cpu_ticks
        let busy = UInt64(user) + UInt64(system) + UInt64(nice)
        return (busy, busy + UInt64(idle))
    }

    static func run(_ executable: String, _ arguments: [String]) -> String? {
        let process = Process()
        let pipe = Pipe()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return nil }
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        return String(decoding: data, as: UTF8.self)
    }
}
