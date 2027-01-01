//
//  WhatTheLoad
//  NetworkSection.swift
//
//  Created by Ngonidzashe Mangudya on 02/01/2027.
//  Copyright (c) 2027 Codecraft Solutions.
//

import SwiftUI

struct NetworkSection: View {
    let monitors: MonitorCoordinator
    let state: PanelState

    var body: some View {
        let network = monitors.network.current
        let wifi = monitors.wifi.current
        let incident = wifi?.incident
        let download = monitors.network.download.points(last: state.range.duration)
        let upload = monitors.network.upload.points(last: state.range.duration)

        VStack(alignment: .leading, spacing: 0) {
            SectionHead(answer: Answers.network(
                download: monitors.network.download.average(last: 5) ?? 0,
                upload: monitors.network.upload.average(last: 5) ?? 0,
                incident: incident,
                isConnected: network?.connectionName != nil
            )) {
                if incident != nil, let since = monitors.wifi.incidentSince {
                    Text("Since \(since.formatted(date: .omitted, time: .shortened)), \(Format.ago(since))").foregroundStyle(Theme.bad)
                } else {
                    HStack(spacing: 10) {
                        SpeedText(arrow: "↓", color: Theme.load1, rate: network?.downloadSpeed ?? 0)
                        SpeedText(arrow: "↑", color: Theme.load3, rate: network?.uploadSpeed ?? 0)
                    }
                    .foregroundStyle(Theme.ink)
                    .fontWeight(.semibold)
                    .fixedSize()
                }
            } control: {
                if incident == nil { RangePicker(range: Bindable(state).range) }
            }

            if let incident, let wifi {
                InternetRoute(wifi: wifi).padding(.top, 8).padding(.bottom, 14)
                QualityTable(wifi: wifi)
                BlockTitle("What to try")
                Text("\(incident.hint) This updates by itself when the connection returns.")
                    .lineSpacing(3)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.bottom, 12)
            }

            AreaGraph(
                title: "Download and upload",
                series: [
                    GraphSeries(name: "Download", points: download, color: Theme.load1),
                    GraphSeries(name: "Upload", points: upload, color: Theme.load3, isFilled: false)
                ],
                duration: state.range.duration,
                scale: GraphScale(highest: (download + upload).map(\.value).max() ?? 0, atLeast: 20_000),
                format: Format.rate
            )
            .padding(.bottom, 10)

            BlockTitle(title: "Connection") {
                if incident == nil, wifi?.isInternetReachable == true {
                    Text("Working").fontWeight(.semibold).foregroundStyle(Theme.good)
                }
            }
            if let name = network?.connectionName {
                ValueRow(label: "Connected by", value: network?.interfaceName.map { "\(name) (\($0))" } ?? name)
            } else {
                ValueRow(label: "Connected by", value: "Nothing")
            }
            if let address = network?.localIP { ValueRow(label: "Address on this network", value: address) }
            if let count = monitors.network.openConnections { ValueRow(label: "Open connections", value: count.formatted()) }

            if incident == nil, let wifi, wifi.isInternetReachable != nil {
                BlockTitle("Quality").padding(.top, 8)
                ValueRow(label: "Internet answers in", value: wifi.internetPing.map(Format.milliseconds) ?? "—")
                ValueRow(label: "Lost packets", value: wifi.internetPacketLoss.map(Format.percent) ?? "—")
                ValueRow(label: "Time to find a site", value: wifi.dnsLookupTime.map(Format.milliseconds) ?? "—")
            }
        }
        .task {
            while !Task.isCancelled {
                await monitors.network.countOpenConnections()
                try? await Task.sleep(for: .seconds(10))
            }
        }
    }
}
