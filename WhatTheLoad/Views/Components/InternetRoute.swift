//
//  WhatTheLoad
//  InternetRoute.swift
//
//  Created by Ngonidzashe Mangudya on 02/01/2027.
//  Copyright (c) 2027 Codecraft Solutions.
//

import SwiftUI

/// The way from this Mac through the router to the internet.
struct InternetRoute: View {
    let wifi: WiFiMetrics

    var body: some View {
        HStack(alignment: .top, spacing: 6) {
            stop("laptopcomputer", "Mac")
            // A router that stays silent while the internet works isn't broken.
            link(wifi.routerPing, isBroken: wifi.isRouterReachable == false && wifi.isInternetReachable == false)
            stop("wifi.router", "Router")
            link(wifi.internetPing, isBroken: wifi.isInternetReachable == false)
            stop("globe", "Internet")
        }
        .accessibilityElement(children: .combine)
    }

    private func stop(_ symbol: String, _ name: String) -> some View {
        VStack(spacing: 3) {
            Image(systemName: symbol).font(.system(size: 18)).frame(height: 22)
            Text(name).font(.system(size: 12)).foregroundStyle(Theme.inkSoft)
        }
        .fixedSize()
    }

    private func link(_ ping: Double?, isBroken: Bool) -> some View {
        VStack(spacing: 4) {
            Text(isBroken ? "No answer" : ping.map(Format.milliseconds) ?? "—")
                .font(.system(size: 12, weight: .semibold).monospacedDigit())
                .foregroundStyle(isBroken ? Theme.bad : Theme.ink)
            Line()
                .stroke(isBroken ? Theme.bad : Theme.load3, style: StrokeStyle(lineWidth: 2, dash: isBroken ? [4, 4] : []))
                .frame(height: 2)
        }
        .frame(maxWidth: .infinity)
    }

    struct Line: Shape {
        func path(in rect: CGRect) -> Path {
            Path { $0.move(to: CGPoint(x: 0, y: rect.midY)); $0.addLine(to: CGPoint(x: rect.maxX, y: rect.midY)) }
        }
    }
}

struct QualityTable: View {
    let wifi: WiFiMetrics

    var body: some View {
        VStack(spacing: 0) {
            row("", ["Ping", "Jitter", "Loss"], isHeader: true)
            row("Router", values(wifi.routerPing, wifi.routerJitter, wifi.routerPacketLoss), isBroken: wifi.isRouterReachable == false && wifi.isInternetReachable == false)
            row("Internet", values(wifi.internetPing, wifi.internetJitter, wifi.internetPacketLoss), isBroken: wifi.isInternetReachable == false)
        }
        .padding(.vertical, 4)
        .lineAbove()
    }

    private func values(_ ping: Double?, _ jitter: Double?, _ loss: Double?) -> [String] {
        // A router that never answers has nothing to lose.
        [ping.map(Format.milliseconds) ?? "—", ping == nil ? "—" : jitter.map(Format.milliseconds) ?? "—", loss.map(Format.percent) ?? "—"]
    }

    private func row(_ name: String, _ values: [String], isHeader: Bool = false, isBroken: Bool = false) -> some View {
        HStack(spacing: 8) {
            Text(name).foregroundStyle(Theme.inkSoft)
            Spacer()
            ForEach(Array(values.enumerated()), id: \.offset) { _, value in
                Text(value)
                    .fontWeight(isHeader ? .regular : .semibold)
                    .foregroundStyle(isHeader ? Theme.inkSoft : isBroken ? Theme.bad : Theme.ink)
                    .frame(width: 58, alignment: .trailing)
            }
        }
        .frame(height: 26)
        .accessibilityElement(children: .combine)
    }
}
