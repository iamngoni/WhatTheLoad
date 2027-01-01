//
//  WhatTheLoad
//  WiFiSection.swift
//
//  Created by Ngonidzashe Mangudya on 02/01/2027.
//  Copyright (c) 2027 Codecraft Solutions.
//

import SwiftUI

struct WiFiSection: View {
    let monitors: MonitorCoordinator

    var body: some View {
        if let wifi = monitors.wifi.current {
            if wifi.isConnected { connected(wifi) } else { disconnected }
        } else {
            SectionHead(answer: "Taking the first readings", detail: "This takes a few seconds")
        }
    }

    private var disconnected: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHead(answer: "Wi-Fi isn’t connected", detail: "No network to measure")
            Text("Join a network from the menu bar, and its signal, speed and quality show here.")
                .lineSpacing(3)
                .fixedSize(horizontal: false, vertical: true)
            Button("Open Wi-Fi Settings") { SystemSettings.open(.wifi) }
                .buttonStyle(PanelButtonStyle(fills: true))
                .padding(.top, 12)
        }
    }

    private func connected(_ wifi: WiFiMetrics) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHead(answer: Answers.wifi(wifi)) {
                Text([wifi.ssid ?? "Name hidden", wifi.band?.description].compactMap { $0 }.joined(separator: ", "))
            } control: {
                Button("Refresh") { monitors.wifi.refresh() }.buttonStyle(PanelButtonStyle())
            }

            if wifi.ssid == nil { permissionCard.padding(.vertical, 6) }

            InternetRoute(wifi: wifi).padding(.top, 8).padding(.bottom, 14)
            QualityTable(wifi: wifi)
            FactRow(facts: facts(wifi))

            if let router = wifi.routerIP { ValueRow(label: "Router address", value: router) }
            if let server = wifi.dnsServer { ValueRow(label: "Name server (DNS)", value: server) }
            ValueRow(label: "Time to find a site", value: wifi.dnsLookupTime.map(Format.milliseconds) ?? "—")

            SpeedTestBlock(test: monitors.speedTest).padding(.top, 8)
        }
    }

    private var permissionCard: some View {
        InsetCard {
            Text("See the network’s name").fontWeight(.semibold)
            SmallNote("macOS only shares it with apps that may use your location. WhatTheLoad uses it for nothing else.")
            Button(monitors.wifi.canRequestLocationPermission ? "Allow location" : "Open Location Settings") {
                if monitors.wifi.canRequestLocationPermission {
                    monitors.wifi.requestLocationPermission()
                } else {
                    SystemSettings.open(.location)
                }
            }
            .buttonStyle(PanelButtonStyle(fills: true))
            .padding(.top, 6)
        }
    }

    private func facts(_ wifi: WiFiMetrics) -> [Fact] {
        var facts: [Fact] = []
        if let signal = wifi.signalStrength {
            facts.append(Fact(value: "\(signal) dBm", label: "Signal", color: signal >= -60 ? Theme.good : signal >= -75 ? Theme.warn : Theme.bad))
        }
        if let noise = wifi.noiseFloor, noise != 0 { facts.append(Fact(value: "\(noise) dBm", label: "Noise")) }
        if let rate = wifi.linkRate, rate > 0 {
            facts.append(Fact(value: rate >= 1000 ? String(format: "%.1f Gbps", rate / 1000) : String(format: "%.0f Mbps", rate), label: "Link speed"))
        }
        return facts
    }
}

struct SpeedTestBlock: View {
    @ObservedObject var test: SpeedTest

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            BlockTitle(title: "Speed test") {
                Button(test.isRunning ? "Testing…" : test.hasResult ? "Test again" : "Test now") { Task { await test.run() } }
                    .buttonStyle(PanelButtonStyle())
                    .disabled(test.isRunning)
            }
            if test.hasResult {
                HStack {
                    result(test.downloadSpeed, "Download")
                    result(test.uploadSpeed, "Upload")
                }
            } else {
                SmallNote(test.didFail ? "The test couldn’t finish. Check the connection and try again." : "Uses about 11 MB of data.")
            }
        }
    }

    private func result(_ speed: Double, _ name: String) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(speed > 0 ? String(format: speed < 10 ? "%.1f Mbps" : "%.0f Mbps", speed) : "—").font(.system(size: 15, weight: .semibold))
            Text(name).font(.system(size: 12)).foregroundStyle(Theme.inkSoft)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }
}
