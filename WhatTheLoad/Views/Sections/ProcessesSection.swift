//
//  WhatTheLoad
//  ProcessesSection.swift
//
//  Created by Ngonidzashe Mangudya on 02/01/2027.
//  Copyright (c) 2027 Codecraft Solutions.
//

import SwiftUI

struct ProcessesSection: View {
    enum Order { case name, cpu, memory }

    let monitor: ProcessMonitor
    @Bindable var state: PanelState
    @State private var order = Order.cpu

    var body: some View {
        let all = monitor.current?.processes ?? []
        let shown = filtered(all)

        VStack(alignment: .leading, spacing: 0) {
            SectionHead(
                answer: answer,
                detail: state.processSearch.isEmpty ? "\(all.count.formatted()) processes" : "\(shown.count.formatted()) of \(all.count.formatted()) processes"
            )
            search.padding(.bottom, 6)
            header
            if let selected = all.first(where: { $0.id == state.selectedProcess }) {
                ProcessDetailsCard(process: selected, history: monitor.history) { state.selectedProcess = nil }
                    .id(selected.id)
                    .padding(.bottom, 6)
            }
            LazyVStack(spacing: 0) {
                ForEach(shown.filter { $0.id != state.selectedProcess }.prefix(200)) { process in
                    Button { state.selectedProcess = process.id } label: { row(process) }
                        .buttonStyle(.plain)
                        .accessibilityHint("Shows details")
                }
            }
            if shown.isEmpty, !all.isEmpty { SmallNote("No process has that in its name.").padding(.top, 6) }
        }
    }

    private var answer: String {
        guard let app = monitor.load.busiest(1).first, app.share >= 1 else { return "Nothing is working hard" }
        return "\(app.name) is using the most CPU"
    }

    private var search: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass").foregroundStyle(Theme.inkSoft)
            TextField("Find a process or app", text: $state.processSearch).textFieldStyle(.plain)
            if !state.processSearch.isEmpty {
                Button { state.processSearch = "" } label: { Image(systemName: "xmark.circle.fill").foregroundStyle(Theme.inkSoft) }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Clear")
            }
        }
        .padding(.horizontal, 8)
        .frame(height: 28)
        .background(Theme.rail, in: RoundedRectangle(cornerRadius: 6))
    }

    private var header: some View {
        HStack(spacing: 8) {
            sortButton("Name", .name).frame(maxWidth: .infinity, alignment: .leading)
            sortButton("CPU", .cpu).frame(width: 56, alignment: .trailing)
            sortButton("Memory", .memory).frame(width: 66, alignment: .trailing)
        }
        .frame(height: 26)
    }

    private func sortButton(_ title: String, _ column: Order) -> some View {
        Button { order = column } label: {
            Text(order == column ? title + (column == .name ? " ↑" : " ↓") : title)
                .font(.system(size: 12, weight: order == column ? .semibold : .regular))
                .foregroundStyle(order == column ? Theme.ink : Theme.inkSoft)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Sort by \(title)")
        .accessibilityAddTraits(order == column ? .isSelected : [])
    }

    private func row(_ process: ProcessDetails) -> some View {
        HStack(spacing: 8) {
            Text(process.name).lineLimit(1).truncationMode(.middle).frame(maxWidth: .infinity, alignment: .leading)
            Text(ProcessDetailsCard.cpu(process.cpuUsage)).frame(width: 56, alignment: .trailing)
            Text(Format.memory(process.memoryUsage)).frame(width: 66, alignment: .trailing)
        }
        .frame(height: 30)
        .lineAbove()
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }

    private func filtered(_ processes: [ProcessDetails]) -> [ProcessDetails] {
        let search = state.processSearch
        let found = search.isEmpty ? processes : processes.filter {
            $0.name.localizedCaseInsensitiveContains(search) || ProcessSampler.enclosingApp(in: $0.executablePath)?.localizedCaseInsensitiveContains(search) == true
        }
        return found.sorted { first, second in
            switch order {
            case .name: first.name.localizedCaseInsensitiveCompare(second.name) == .orderedAscending
            case .cpu: first.cpuUsage == second.cpuUsage ? first.memoryUsage > second.memoryUsage : first.cpuUsage > second.cpuUsage
            case .memory: first.memoryUsage > second.memoryUsage
            }
        }
    }
}

struct ProcessDetailsCard: View {
    let process: ProcessDetails
    let history: [ProcessMetrics]
    let onClose: () -> Void
    @State private var openFiles: Int?
    @State private var sockets: Int?
    @State private var pendingSignal: Int32?
    @State private var problem: String?

    static func cpu(_ value: Double) -> String { String(format: "%.1f%%", value) }

    var body: some View {
        InsetCard {
            Button(action: onClose) {
                HStack(spacing: 8) {
                    Text(process.name).lineLimit(1).truncationMode(.middle).frame(maxWidth: .infinity, alignment: .leading)
                    Text(Self.cpu(process.cpuUsage))
                    Text(Format.memory(process.memoryUsage)).frame(width: 58, alignment: .trailing)
                }
                .fontWeight(.semibold)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Closes the details")

            Text(Format.path(process.executablePath)).font(.system(size: 12)).foregroundStyle(Theme.inkSoft).lineLimit(1).truncationMode(.middle).textSelection(.enabled)

            HStack(spacing: 12) {
                trend("CPU", trendPoints(\.cpuUsage), Theme.load1, floor: 2)
                trend("Memory", trendPoints { Double($0.memoryUsage) }, Theme.load2, floor: 50_000_000)
            }
            .padding(.vertical, 6)

            ValueRow(label: "Process number", value: "\(process.id)")
            ValueRow(label: "Open files", value: openFiles?.formatted() ?? "…")
            ValueRow(label: "Sockets", value: sockets?.formatted() ?? "…")

            if let pendingSignal {
                ConfirmCard(
                    question: pendingSignal == SIGKILL ? "Force \(process.name) to quit?" : "Quit \(process.name)?",
                    detail: pendingSignal == SIGKILL ? "It stops at once. Anything you haven’t saved in it is lost." : "It is asked to close, and may take a moment.",
                    keep: "Cancel",
                    confirm: pendingSignal == SIGKILL ? "Force quit" : "Quit"
                ) { self.pendingSignal = nil } onConfirm: {
                    send(pendingSignal)
                    self.pendingSignal = nil
                }
            } else {
                HStack(spacing: 6) {
                    Button("Show") { NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: process.executablePath)]) }
                        .buttonStyle(PanelButtonStyle(fills: true))
                        .disabled(!process.executablePath.hasPrefix("/"))
                    Button("Quit") { pendingSignal = SIGTERM }.buttonStyle(PanelButtonStyle(fills: true))
                    Button("Force quit") { pendingSignal = SIGKILL }.buttonStyle(PanelButtonStyle(isDestructive: true, fills: true))
                }
                .padding(.top, 6)
            }
            if let problem { SmallNote(problem).padding(.top, 4) }
        }
        .task { await inspect() }
    }

    private func trend(_ name: String, _ points: [SamplePoint], _ color: Color, floor: Double) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Sparkline(series: [(points, color)], duration: 300, floor: floor).frame(height: 30)
            Text(name).font(.system(size: 12)).foregroundStyle(Theme.inkSoft)
        }
    }

    private func trendPoints(_ value: (ProcessDetails) -> Double) -> [SamplePoint] {
        history.compactMap { sample in
            sample.processes.first { $0.id == process.id }.map { SamplePoint(date: sample.timestamp, value: value($0)) }
        }
    }

    private func inspect() async {
        let pid = process.id
        let counts = await Task.detached(priority: .utility) { () -> (files: Int, sockets: Int) in
            let lines = (ProcessSampler.run("/usr/sbin/lsof", ["-n", "-P", "-p", "\(pid)"]) ?? "").split(separator: "\n").dropFirst()
            return (lines.count, lines.filter { $0.contains("IPv4") || $0.contains("IPv6") || $0.contains(" unix ") }.count)
        }.value
        openFiles = counts.files
        sockets = counts.sockets
    }

    private func send(_ signal: Int32) {
        if kill(process.id, signal) == 0 {
            problem = nil
        } else {
            problem = errno == EPERM ? "macOS doesn’t allow that. \(process.name) belongs to the system or another user." : "\(process.name) is no longer running."
        }
    }
}
