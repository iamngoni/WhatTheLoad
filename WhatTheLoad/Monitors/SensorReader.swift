//
//  WhatTheLoad
//  SensorReader.swift
//
//  Created by Ngonidzashe Mangudya on 02/01/2027.
//  Copyright (c) 2027 Codecraft Solutions.
//

import Foundation
import IOKit

/// Reads temperatures and power from the SMC.
///
/// Sensor names differ from chip to chip, so this looks through the names the
/// Mac has: "Tp" and "Te" are performance and efficiency cores, "Tg" the GPU.
/// Not thread-safe: use it from one queue.
nonisolated final class SensorReader {
    private enum Command {
        static let read: UInt8 = 5
        static let keyAtIndex: UInt8 = 8
        static let keyInfo: UInt8 = 9
    }

    private var connection: io_connect_t = 0
    private var cpuKeys: [UInt32] = []
    private var gpuKeys: [UInt32] = []
    private var hasSystemPower = false
    private var hasBatteryTemperature = false

    init() {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"))
        guard service != 0 else { return }
        defer { IOObjectRelease(service) }
        guard IOServiceOpen(service, mach_task_self_, 0, &connection) == KERN_SUCCESS else {
            connection = 0
            return
        }
        findSensors()
    }

    deinit {
        if connection != 0 { IOServiceClose(connection) }
    }

    func read() -> SensorReadings {
        SensorReadings(
            cpuTemperature: averageTemperature(cpuKeys),
            gpuTemperature: averageTemperature(gpuKeys),
            systemPower: hasSystemPower ? value(Self.code("PSTR")).flatMap { $0 > 0 && $0 < 1000 ? $0 : nil } : nil,
            batteryTemperature: hasBatteryTemperature ? averageTemperature([Self.code("TB0T")]) : nil
        )
    }

    private func averageTemperature(_ keys: [UInt32]) -> Double? {
        let values = keys.compactMap(value).filter(Self.isPlausible)
        guard !values.isEmpty else { return nil }
        return values.reduce(0, +) / Double(values.count)
    }

    /// Sensors of sleeping cores report exactly 40, or a few degrees around zero.
    static func isPlausible(_ temperature: Double) -> Bool {
        temperature > 10 && temperature < 125 && temperature != 40
    }

    private func findSensors() {
        guard let answer = call(Self.code("#KEY"), Command.read, size: 4) else { return }
        let count = answer[48..<52].reduce(UInt32(0)) { $0 << 8 | UInt32($1) }
        var cpu: [UInt32] = [], gpu: [UInt32] = []

        for index in 0..<min(count, 10_000) {
            guard let answer = call(0, Command.keyAtIndex, index: index) else { continue }
            let key = Self.word(answer, at: 0)
            switch key >> 16 {
            case Self.code("Tp"), Self.code("Te"): if isFloat(key) { cpu.append(key) }
            case Self.code("Tg"): if isFloat(key) { gpu.append(key) }
            case Self.code("TB"): if key == Self.code("TB0T") { hasBatteryTemperature = isFloat(key) }
            case Self.code("PS"): if key == Self.code("PSTR") { hasSystemPower = isFloat(key) }
            default: break
            }
        }
        cpuKeys = Self.spread(cpu.filter { value($0).map(Self.isPlausible) ?? false }, 16)
        gpuKeys = Self.spread(gpu.filter { value($0).map(Self.isPlausible) ?? false }, 8)
    }

    /// Evenly picked keys: a few sensors give the same average as a hundred.
    static func spread(_ keys: [UInt32], _ limit: Int) -> [UInt32] {
        guard keys.count > limit else { return keys }
        return (0..<limit).map { keys[$0 * keys.count / limit] }
    }

    private func isFloat(_ key: UInt32) -> Bool {
        guard let answer = call(key, Command.keyInfo) else { return false }
        return Self.word(answer, at: 32) == Self.code("flt ")
    }

    private func value(_ key: UInt32) -> Double? {
        guard let answer = call(key, Command.read, size: 4) else { return nil }
        let number = Float(bitPattern: Self.word(answer, at: 48))
        return number.isFinite ? Double(number) : nil
    }

    /// The driver takes and returns 80 bytes: key, then size at 28, command at
    /// 42, index at 44 and up to 32 bytes of data at 48.
    private func call(_ key: UInt32, _ command: UInt8, size: UInt32 = 0, index: UInt32 = 0) -> [UInt8]? {
        guard connection != 0 else { return nil }
        var input = [UInt8](repeating: 0, count: 80)
        var output = input
        var length = output.count
        input.withUnsafeMutableBytes {
            $0.storeBytes(of: key, as: UInt32.self)
            $0.storeBytes(of: size, toByteOffset: 28, as: UInt32.self)
            $0.storeBytes(of: index, toByteOffset: 44, as: UInt32.self)
        }
        input[42] = command
        let result = IOConnectCallStructMethod(connection, 2, &input, input.count, &output, &length)
        return result == KERN_SUCCESS && length == 80 && output[40] == 0 ? output : nil
    }

    private static func word(_ bytes: [UInt8], at offset: Int) -> UInt32 {
        bytes.withUnsafeBytes { $0.loadUnaligned(fromByteOffset: offset, as: UInt32.self) }
    }

    private static func code(_ name: String) -> UInt32 {
        name.utf8.reduce(0) { $0 << 8 | UInt32($1) }
    }
}
