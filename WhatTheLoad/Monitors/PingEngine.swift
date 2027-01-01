//
//  WhatTheLoad
//  PingEngine.swift
//
//  Created by Ngonidzashe Mangudya on 02/01/2027.
//  Copyright (c) 2027 Codecraft Solutions.
//

import Foundation
import Network

/// Measures how long a host takes to answer, by opening a connection to it
/// about once a second. A refused connection is an answer too.
nonisolated final class PingEngine: @unchecked Sendable {
    struct Quality: Equatable {
        var ping: Double?
        var jitter: Double?
        var loss: Double?
        /// None until there have been a few attempts.
        var isReachable: Bool?
    }

    private static let window = 100
    /// Fewer attempts say nothing about how steady a connection is.
    private static let enough = 10
    private static let timeout: TimeInterval = 2
    private static let pause: TimeInterval = 1

    private let host: String
    private let port: UInt16
    private let queue = DispatchQueue(label: "WhatTheLoad.PingEngine", qos: .utility)
    private var connection: NWConnection?
    private var isRunning = false
    private var attempt = 0
    private var results: [Double?] = []

    init(host: String, port: UInt16 = 80) {
        self.host = host
        self.port = port
    }

    var quality: Quality { queue.sync { Self.quality(of: results) } }

    func start() {
        queue.async {
            guard !self.isRunning else { return }
            self.isRunning = true
            self.connect()
        }
    }

    func stop() {
        queue.async {
            self.isRunning = false
            self.attempt += 1
            self.connection?.cancel()
            self.connection = nil
        }
    }

    private func connect() {
        guard isRunning, let port = NWEndpoint.Port(rawValue: port) else { return }
        attempt += 1
        let current = attempt
        let startedAt = DispatchTime.now()
        let connection = NWConnection(host: NWEndpoint.Host(host), port: port, using: .tcp)
        self.connection = connection

        connection.stateUpdateHandler = { [weak self] state in
            switch state {
            case .ready, .waiting(.posix(.ECONNREFUSED)), .failed(.posix(.ECONNREFUSED)):
                let elapsed = DispatchTime.now().uptimeNanoseconds - startedAt.uptimeNanoseconds
                self?.finish(current, milliseconds: Double(elapsed) / 1_000_000)
            case .failed:
                self?.finish(current, milliseconds: nil)
            default:
                break
            }
        }
        connection.start(queue: queue)
        queue.asyncAfter(deadline: .now() + Self.timeout) { [weak self] in
            self?.finish(current, milliseconds: nil)
        }
    }

    private func finish(_ finished: Int, milliseconds: Double?) {
        guard finished == attempt, isRunning else { return }
        attempt += 1
        connection?.cancel()
        connection = nil
        results.append(milliseconds)
        if results.count > Self.window { results.removeFirst() }
        queue.asyncAfter(deadline: .now() + Self.pause) { [weak self] in self?.connect() }
    }

    private static func middle(of values: [Double]) -> Double? {
        values.isEmpty ? nil : values.sorted()[values.count / 2]
    }

    static func quality(of results: [Double?]) -> Quality {
        let answers = results.compactMap { $0 }
        let recent = results.suffix(5)
        // A single hiccup, as Wi-Fi has now and then, doesn't make a connection shaky.
        let latest = zip(answers, answers.dropFirst()).map { abs($1 - $0) }.suffix(30).sorted()
        let steps = latest.dropLast(latest.count / 10)
        return Quality(
            ping: middle(of: recent.compactMap { $0 }),
            jitter: results.count < enough || steps.isEmpty ? nil : steps.reduce(0, +) / Double(steps.count),
            loss: results.count < enough ? nil : Double(results.count - answers.count) / Double(results.count) * 100,
            isReachable: results.count < 3 ? nil : recent.contains { $0 != nil }
        )
    }
}
