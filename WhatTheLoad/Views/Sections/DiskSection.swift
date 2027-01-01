//
//  WhatTheLoad
//  DiskSection.swift
//
//  Created by Ngonidzashe Mangudya on 02/01/2027.
//  Copyright (c) 2027 Codecraft Solutions.
//

import SwiftUI

struct DiskSection: View {
    let monitor: DiskMonitor
    let state: PanelState
    @State private var cleaning: DiskCleanupCategoryKey?
    @State private var trashing: DiskSpaceConsumer?

    var body: some View {
        if let volume = monitor.current?.volumes.first {
            content(volume)
                .onAppear { monitor.analyzeSpaceIfNeeded() }
        } else {
            SectionHead(answer: "Taking the first readings", detail: "This takes a few seconds")
        }
    }

    private func content(_ volume: VolumeInfo) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHead(answer: Answers.disk(free: volume.free, total: volume.total, cleanable: monitor.cleanableSize)) {
                Text("\(Format.storage(volume.free)) free of \(Format.storage(volume.total))")
            } control: { health }
            SplitBar(parts: [(Double(volume.used) / Double(max(volume.total, 1)), Theme.load1)], height: 12).padding(.bottom, 12)

            activity
            otherVolumes
            cleanup
            folders("Largest folders", monitor.largestConsumers, isLoading: monitor.isAnalyzingSpace)
            folders("Largest caches", monitor.largestCacheEntries, isLoading: false)
        }
    }

    @ViewBuilder private var health: some View {
        switch monitor.smartStatus {
        case .verified: Text("Healthy").font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.good)
        case .failing: Text("Failing, back up now").font(.system(size: 12, weight: .semibold)).foregroundStyle(Theme.bad)
        case .unknown: EmptyView()
        }
    }

    @ViewBuilder private var activity: some View {
        let reading = monitor.reading.points(last: state.range.duration)
        let writing = monitor.writing.points(last: state.range.duration)
        BlockTitle(title: "Reading and writing") { RangePicker(range: Bindable(state).range) }
        AreaGraph(
            title: "Reading and writing",
            series: [
                GraphSeries(name: "Read", points: reading, color: Theme.load1),
                GraphSeries(name: "Write", points: writing, color: Theme.load3, isFilled: false)
            ],
            duration: state.range.duration,
            scale: GraphScale(highest: (reading + writing).map(\.value).max() ?? 0, atLeast: 1_000_000),
            format: Format.rate,
            height: 90
        )
        HStack(spacing: 20) {
            KeyRow(color: Theme.load1, name: "Read", value: Format.rate(monitor.current?.readSpeed ?? 0))
            KeyRow(color: Theme.load3, name: "Write", value: Format.rate(monitor.current?.writeSpeed ?? 0))
        }
        .padding(.vertical, 6)
    }

    @ViewBuilder private var otherVolumes: some View {
        let others = monitor.current?.volumes.dropFirst() ?? []
        if !others.isEmpty {
            BlockTitle("Other disks")
            ForEach(Array(others), id: \.path) { volume in
                VStack(spacing: 4) {
                    HStack {
                        Text(volume.name).lineLimit(1)
                        Spacer()
                        Text("\(Format.storage(volume.free)) free").foregroundStyle(Theme.inkSoft)
                    }
                    SplitBar(parts: [(Double(volume.used) / Double(max(volume.total, 1)), Theme.load1)], height: 6)
                }
                .padding(.bottom, 10)
                .accessibilityElement(children: .combine)
            }
        }
    }

    @ViewBuilder private var cleanup: some View {
        BlockTitle(title: "Safe to clean") {
            if monitor.isAnalyzingSpace || monitor.isCleaningUpSpace {
                HStack(spacing: 6) {
                    ProgressView().controlSize(.mini)
                    Text(monitor.isCleaningUpSpace ? "Cleaning…" : "Looking…")
                }
            } else if let last = monitor.lastSpaceAnalysisAt {
                Button("Checked \(Format.ago(last))") { monitor.refreshSpaceAnalysis() }
                    .buttonStyle(.plain)
                    .help("Check again")
            }
        }
        ForEach(monitor.cleanupCategories) { category in
            if cleaning == category.key {
                ConfirmCard(
                    question: "Clean \(Format.storage(category.size)) of \(category.title)?",
                    detail: category.key.consequence,
                    keep: "Keep them",
                    confirm: "Clean \(Format.storage(category.size))"
                ) { cleaning = nil } onConfirm: {
                    cleaning = nil
                    monitor.cleanCategory(category.key)
                }
                .padding(.bottom, 6)
            } else {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 1) {
                        Text(category.title)
                        Text(category.size > 0 ? Format.storage(category.size) : "Nothing to clean").font(.system(size: 12)).foregroundStyle(Theme.inkSoft)
                    }
                    Spacer()
                    Button("Show") { monitor.revealCategory(category.key) }.buttonStyle(PanelButtonStyle())
                    Button("Clean") { cleaning = category.key }
                        .buttonStyle(PanelButtonStyle(isDestructive: true))
                        .disabled(category.size == 0 || monitor.isCleaningUpSpace)
                        .accessibilityLabel("Clean \(category.title)")
                }
                .frame(height: 44)
            }
        }
        if let status = monitor.cleanupStatus { SmallNote(status).padding(.vertical, 6) }
    }

    @ViewBuilder private func folders(_ title: String, _ folders: [DiskSpaceConsumer], isLoading: Bool) -> some View {
        if !folders.isEmpty || isLoading {
            BlockTitle(title).padding(.top, 8)
            if folders.isEmpty { SmallNote("Adding up your folders. This can take a minute.") }
            ForEach(folders) { folder in
                if trashing?.id == folder.id {
                    ConfirmCard(
                        question: "Move \(folder.name) to the Trash?",
                        detail: "\(Format.path(folder.path)), \(Format.storage(folder.size)). You can put it back from the Trash.",
                        keep: "Keep it",
                        confirm: "Move to Trash"
                    ) { trashing = nil } onConfirm: {
                        trashing = nil
                        monitor.moveItemToTrash(folder)
                    }
                    .padding(.bottom, 6)
                } else {
                    FolderRow(folder: folder, canTrash: !DiskMonitor.isEssential(folder.path)) { trashing = folder }
                }
            }
        }
    }
}

struct FolderRow: View {
    let folder: DiskSpaceConsumer
    let canTrash: Bool
    let onTrash: () -> Void

    var body: some View {
        HStack(spacing: 8) {
            VStack(alignment: .leading, spacing: 1) {
                Text((folder.name as NSString).lastPathComponent)
                Text(Format.path(folder.path)).font(.system(size: 12)).foregroundStyle(Theme.inkSoft)
            }
            .lineLimit(1)
            .truncationMode(.middle)
            Spacer(minLength: 4)
            Text(Format.storage(folder.size)).fontWeight(.semibold)
            iconButton("folder", "Show \(folder.name) in Finder", Theme.inkSoft) {
                NSWorkspace.shared.activateFileViewerSelecting([URL(fileURLWithPath: folder.path)])
            }
            if canTrash { iconButton("trash", "Move \(folder.name) to the Trash", Theme.bad, action: onTrash) }
        }
        .frame(height: 42)
    }

    private func iconButton(_ symbol: String, _ label: String, _ color: Color, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: symbol).font(.system(size: 13)).foregroundStyle(color).frame(width: 22, height: 26).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .help(label)
        .accessibilityLabel(label)
    }
}
