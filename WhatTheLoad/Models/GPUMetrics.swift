//
//  WhatTheLoad
//  GPUMetrics.swift
//
//  Created by Ngonidzashe Mangudya on 02/01/2027.
//  Copyright (c) 2027 Codecraft Solutions.
//

import Foundation

struct GPUMetrics {
    let timestamp: Date
    let usage: Double
    let rendering: Double?
    let tiling: Double?
    let memoryInUse: UInt64?
}

struct SensorReadings {
    var cpuTemperature: Double?
    var gpuTemperature: Double?
    /// Watts for the whole Mac.
    var systemPower: Double?
    var batteryTemperature: Double?
}
