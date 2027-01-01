//
//  WhatTheLoad
//  CPUTopology.swift
//
//  Created by Ngonidzashe Mangudya on 02/01/2027.
//  Copyright (c) 2027 Codecraft Solutions.
//

import Foundation
import IOKit

/// Which logical cores are performance cores and which are efficiency cores.
struct CPUTopology {
    let performance: [Int]
    let efficiency: [Int]

    static let current = CPUTopology.read()

    /// Empty on Macs whose cores are all alike.
    private static func read() -> CPUTopology {
        var groups: [String: [Int]] = [:]
        let cpus = IORegistryEntryFromPath(kIOMainPortDefault, "IODeviceTree:/cpus")
        guard cpus != 0 else { return CPUTopology(performance: [], efficiency: []) }
        defer { IOObjectRelease(cpus) }

        var iterator: io_iterator_t = 0
        guard IORegistryEntryGetChildIterator(cpus, "IODeviceTree", &iterator) == KERN_SUCCESS else {
            return CPUTopology(performance: [], efficiency: [])
        }
        defer { IOObjectRelease(iterator) }

        var core = IOIteratorNext(iterator)
        while core != 0 {
            func bytes(_ key: String) -> Data? {
                IORegistryEntryCreateCFProperty(core, key as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue() as? Data
            }
            if let type = bytes("cluster-type")?.first, let id = bytes("logical-cpu-id") ?? bytes("cpu-id"), let number = id.first {
                groups[String(UnicodeScalar(type)), default: []].append(Int(number))
            }
            IOObjectRelease(core)
            core = IOIteratorNext(iterator)
        }
        return CPUTopology(
            performance: groups.filter { $0.key != "E" }.values.flatMap { $0 }.sorted(),
            efficiency: (groups["E"] ?? []).sorted()
        )
    }
}
