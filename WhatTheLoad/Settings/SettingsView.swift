//
//  WhatTheLoad
//  SettingsView.swift
//
//  Created by Ngonidzashe Mangudya on 02/01/2027.
//  Copyright (c) 2027 Codecraft Solutions.
//

import ServiceManagement
import SwiftUI

struct SettingsView: View {
    let monitors: MonitorCoordinator
    let historyStore: HistoryStore
    @ObservedObject private var settings = AppSettings.shared
    @ObservedObject private var updates = UpdateCoordinator.shared
    @State private var opensAtLogin = SMAppService.mainApp.status == .enabled
    @State private var loginProblem: String?
    @State private var isResetting = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionHead(answer: "Settings", detail: "Changes apply right away")
            menuBar
            alerts
            lowBattery
            intervals
            updateBlock
            app
        }
        .task(id: intervalValues) {
            // Wait until a slider rests before the checks start again.
            guard intervalValues != monitors.appliedIntervals else { return }
            try? await Task.sleep(for: .milliseconds(600))
            if !Task.isCancelled { monitors.restartAll() }
        }
    }

    @ViewBuilder private var menuBar: some View {
        let items = settings.menuBarItems
        BlockTitle("In the menu bar", note: "Up to 3")
        ForEach(MenuBarItem.allCases) { item in
            let place = items.firstIndex(of: item)
            SwitchRow(item.label, note: place.map { ["1st", "2nd", "3rd"][min($0, 2)] }, isOn: Binding {
                place != nil
            } set: { isOn in
                settings.menuBarItems = isOn ? items + [item] : items.filter { $0 != item }
            })
            .disabled(place == nil && items.count >= 3)
        }
    }

    @ViewBuilder private var alerts: some View {
        BlockTitle("Alerts")
        SwitchRow("Tell me when something is wrong", isOn: $settings.alertsEnabled)
        if settings.alertsEnabled {
            SwitchRow("Show it as a pop-up", isOn: $settings.alertPopupsEnabled)
            SliderRow(title: "CPU above", value: $settings.cpuUsageAlertThreshold, range: 50...100, format: Format.percent)
            SliderRow(title: "CPU hotter than", value: $settings.cpuTempAlertThreshold, range: 60...110, format: Format.temperature)
            SliderRow(title: "Lost packets", value: $settings.packetLossAlertThreshold, range: 1...20, format: Format.percent)
            SliderRow(title: "Jitter", value: $settings.jitterAlertThreshold, range: 5...150, step: 5, format: Format.milliseconds)
            SliderRow(title: "Disk space under", value: $settings.lowDiskFreePercentThreshold, range: 2...30, format: Format.percent)
            SliderRow(title: "Wait between", value: $settings.alertsCooldownMinutes, range: 1...60) { String(format: "%.0f min", $0) }
            SwitchRow("Quiet hours", isOn: $settings.alertsQuietHoursEnabled)
            if settings.alertsQuietHoursEnabled {
                HourRow(title: "From", hour: $settings.alertsQuietHoursStartHour)
                HourRow(title: "To", hour: $settings.alertsQuietHoursEndHour)
            }
        }
    }

    @ViewBuilder private var lowBattery: some View {
        BlockTitle("Low battery")
        SwitchRow("Warn me", isOn: $settings.lowBatteryAlertsEnabled)
        if settings.lowBatteryAlertsEnabled {
            SliderRow(title: "Battery under", value: $settings.lowBatteryAlertThreshold, range: 5...50, format: Format.percent)
        }
        SwitchRow("Check less often when low", isOn: $settings.batteryAutomationEnabled)
        if settings.batteryAutomationEnabled {
            SliderRow(title: "Starts at", value: $settings.batteryAutomationThreshold, range: 5...60, format: Format.percent)
            SwitchRow("Open Battery Settings too", isOn: $settings.batteryAutomationAutoOpenSettings)
        }
    }

    @ViewBuilder private var intervals: some View {
        BlockTitle("How often to check")
        interval("CPU", $settings.cpuPollInterval, 0.5...10, step: 0.5)
        interval("GPU", $settings.gpuPollInterval, 1...30)
        interval("Memory", $settings.memoryPollInterval, 1...30)
        interval("Network", $settings.networkPollInterval, 0.5...10, step: 0.5)
        interval("Wi-Fi", $settings.wifiPollInterval, 0.5...10, step: 0.5)
        interval("Disk", $settings.diskPollInterval, 1...60)
        interval("Processes", $settings.processesPollInterval, 1...30)
        interval("Battery", $settings.batteryPollInterval, 5...120, step: 5)
    }

    private func interval(_ title: String, _ value: Binding<Double>, _ range: ClosedRange<Double>, step: Double = 1) -> some View {
        SliderRow(title: title, value: value, range: range, step: step) { String(format: $0 == $0.rounded() ? "%.0f s" : "%.1f s", $0) }
    }

    private var intervalValues: [Double] { settings.intervals }

    @ViewBuilder private var updateBlock: some View {
        BlockTitle("Updates", note: "Version \(updates.currentVersion)")
        SwitchRow("Install updates automatically", isOn: $updates.updatesAutomatically).disabled(!updates.isConfigured)
        Button("Check for updates") { updates.checkForUpdates() }
            .buttonStyle(PanelButtonStyle(fills: true))
            .padding(.top, 4)
            .padding(.bottom, 12)
    }

    @ViewBuilder private var app: some View {
        BlockTitle("This app")
        SwitchRow("Open when I log in", isOn: Binding { opensAtLogin } set: { setOpensAtLogin($0) })
        if let loginProblem { SmallNote(loginProblem) }
        if isResetting {
            ConfirmCard(
                question: "Put every setting back?",
                detail: "Your history stays.",
                keep: "Cancel",
                confirm: "Reset settings"
            ) { isResetting = false } onConfirm: {
                isResetting = false
                settings.resetToDefaults()
                monitors.setPowerSaveMode(false)
                monitors.restartAll()
            }
            .padding(.top, 6)
        } else {
            HStack(spacing: 6) {
                Button("Export diagnostics") {
                    DiagnosticsExporter.export(monitors: monitors, historyStore: historyStore, settings: settings)
                }
                .buttonStyle(PanelButtonStyle(fills: true))
                Button("Reset settings") { isResetting = true }.buttonStyle(PanelButtonStyle(isDestructive: true, fills: true))
            }
            .padding(.top, 6)
        }
        if !settings.lastDiagnosticsExportStatus.isEmpty { SmallNote(settings.lastDiagnosticsExportStatus).padding(.top, 6) }
    }

    private func setOpensAtLogin(_ isOn: Bool) {
        do {
            if isOn { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
            loginProblem = nil
        } catch {
            loginProblem = "macOS didn’t allow that. \(error.localizedDescription)"
        }
        opensAtLogin = SMAppService.mainApp.status == .enabled
    }
}
