import SwiftUI
import AppKit
import Sentry

class AppDelegate: NSObject, NSApplicationDelegate, NSPopoverDelegate {
    private var statusItem: NSStatusItem!
    private var popover: NSPopover!
    private let monitors = MonitorCoordinator.shared
    private let settings = AppSettings.shared
    private let historyStore = HistoryStore.shared
    private let updates = UpdateCoordinator.shared
    private let panel = PanelState()
    private var menuBarController: MenuBarController!
    private var alertRulesEngine: AlertRulesEngine?
    private var lowBatteryAlertTimer: Timer?
    private var lowBatteryAlertShown = false
    private var batteryAutomationTimer: Timer?
    private var batterySettingsOpenedAt: Date?

    func applicationDidFinishLaunching(_ notification: Notification) {
        // Tests bring their own data and must not touch the real history.
        guard ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] == nil else { return }

        SentrySDK.start { options in
            options.dsn = "https://35ac070adb331566ef6c6b66d6ac5768@o1107818.ingest.us.sentry.io/4511069877960709"
            options.tracesSampleRate = 0.2
            options.enableUncaughtNSExceptionReporting = true
        }

        NSApp.setActivationPolicy(.accessory)
        monitors.setPowerSaveMode(settings.powerSaveModeActive)

        // Start monitoring
        monitors.startAll()
        historyStore.start(with: monitors)

        // Create status item
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)

        if let button = statusItem.button {
            button.action = #selector(handleStatusItemClick(_:))
            button.target = self
            button.sendAction(on: [.leftMouseUp, .rightMouseUp])
        }

        // Create and start menu bar controller
        menuBarController = MenuBarController(statusItem: statusItem, monitors: monitors)
        menuBarController.startUpdating()

        startAlertRulesEngine()
        startLowBatteryAlertMonitoring()
        startBatteryAutomationMonitoring()

        // Create popover
        popover = NSPopover()
        popover.contentSize = Theme.panelSize
        popover.delegate = self
        popover.behavior = .transient
        popover.contentViewController = NSHostingController(
            rootView: DashboardView(monitors: monitors, historyStore: historyStore, state: panel)
        )

        startUpdates()
    }

    private func startUpdates() {
        updates.canInstall = { [weak self] in
            guard let self else { return false }
            return !self.popover.isShown
                && NSApp.modalWindow == nil
                && !self.monitors.disk.isCleaningUpSpace
        }
        updates.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        guard menuBarController != nil else { return }
        alertRulesEngine?.stop()
        alertRulesEngine = nil
        lowBatteryAlertTimer?.invalidate()
        lowBatteryAlertTimer = nil
        batteryAutomationTimer?.invalidate()
        batteryAutomationTimer = nil
        historyStore.stop()
        menuBarController.stopUpdating()
        monitors.stopAll()
    }

    @objc private func handleStatusItemClick(_ sender: NSStatusBarButton) {
        guard let event = NSApp.currentEvent else {
            togglePopover()
            return
        }

        switch event.type {
        case .rightMouseUp:
            popover.performClose(nil)
            statusItem.menu = statusMenu()
            sender.performClick(nil)
            statusItem.menu = nil
        default:
            togglePopover()
        }
    }

    @objc func togglePopover() {
        guard let button = statusItem.button else { return }

        if popover.isShown {
            popover.performClose(nil)
        } else {
            panel.isVisible = true
            popover.show(relativeTo: button.bounds, of: button, preferredEdge: .minY)
            let window = popover.contentViewController?.view.window
            window?.makeKey()
            // The first graph would start with a focus ring. Tab still goes to it.
            DispatchQueue.main.async { window?.makeFirstResponder(nil) }
        }
    }

    func popoverDidClose(_ notification: Notification) {
        panel.isVisible = false
    }

    private func statusMenu() -> NSMenu {
        let menu = NSMenu()
        menu.addItem(
            withTitle: "Open WhatTheLoad",
            action: #selector(openDashboardFromMenu),
            keyEquivalent: ""
        )
        menu.addItem(
            withTitle: "Check for Updates…",
            action: #selector(checkForUpdates),
            keyEquivalent: ""
        )
        menu.addItem(
            withTitle: "Settings…",
            action: #selector(openSettingsFromMenu),
            keyEquivalent: ","
        )
        menu.addItem(.separator())
        menu.addItem(
            withTitle: "Quit WhatTheLoad",
            action: #selector(quitApplication),
            keyEquivalent: "q"
        )
        menu.items.forEach { $0.target = self }
        return menu
    }

    @objc private func openDashboardFromMenu() {
        if !popover.isShown {
            togglePopover()
        }
    }

    @objc private func openSettingsFromMenu() {
        panel.section = .settings
        openDashboardFromMenu()
    }

    @objc private func checkForUpdates() {
        updates.checkForUpdates()
    }

    @objc private func quitApplication() {
        NSApp.terminate(nil)
    }

    private func startLowBatteryAlertMonitoring() {
        lowBatteryAlertTimer?.invalidate()
        lowBatteryAlertTimer = Timer.scheduledTimer(withTimeInterval: 15.0, repeats: true) { [weak self] _ in
            self?.checkLowBatteryAlert()
        }
        checkLowBatteryAlert()
    }

    private func startAlertRulesEngine() {
        let engine = AlertRulesEngine(
            monitors: monitors,
            historyStore: historyStore,
            settings: settings
        )
        engine.onAlert = { [weak self] severity, title, message in
            guard title != "Low Battery" else { return }
            guard self?.settings.alertPopupsEnabled == true else { return }
            self?.showBlockingAlert(severity: severity, title: title, message: message)
        }
        engine.start()
        alertRulesEngine = engine
    }

    private func startBatteryAutomationMonitoring() {
        batteryAutomationTimer?.invalidate()
        batteryAutomationTimer = Timer.scheduledTimer(withTimeInterval: 20.0, repeats: true) { [weak self] _ in
            self?.evaluateBatteryAutomation()
        }
        evaluateBatteryAutomation()
    }

    private func checkLowBatteryAlert() {
        guard settings.lowBatteryAlertsEnabled else {
            lowBatteryAlertShown = false
            return
        }

        guard let metrics = monitors.battery.current else { return }

        let threshold = settings.lowBatteryAlertThreshold
        let isDischargingOnBattery = metrics.powerSource == .battery && !metrics.isCharging

        if isDischargingOnBattery && metrics.chargePercent <= threshold {
            guard !lowBatteryAlertShown else { return }
            lowBatteryAlertShown = true
            if settings.alertPopupsEnabled {
                showLowBatteryAlert(metrics: metrics, threshold: threshold)
            }
            return
        }

        let hasRecovered = metrics.isCharging || metrics.powerSource != .battery || metrics.chargePercent >= (threshold + 5)
        if hasRecovered {
            lowBatteryAlertShown = false
        }
    }

    private func evaluateBatteryAutomation() {
        guard settings.batteryAutomationEnabled else {
            if settings.powerSaveModeActive {
                setPowerSaveMode(false, reason: "You switched it off.")
            }
            return
        }

        guard let metrics = monitors.battery.current else { return }
        let threshold = settings.batteryAutomationThreshold

        let shouldEnable = metrics.powerSource == .battery &&
            !metrics.isCharging &&
            metrics.chargePercent <= threshold
        let shouldDisable = metrics.isCharging ||
            metrics.powerSource != .battery ||
            metrics.chargePercent >= (threshold + 5)

        if shouldEnable && !settings.powerSaveModeActive {
            setPowerSaveMode(true, reason: String(format: "The battery reached %.0f%%.", metrics.chargePercent))
            if settings.batteryAutomationAutoOpenSettings {
                openBatterySettingsIfNeeded()
            }
        } else if shouldDisable && settings.powerSaveModeActive {
            setPowerSaveMode(false, reason: "The battery is charging or full enough.")
        }
    }

    private func setPowerSaveMode(_ enabled: Bool, reason: String) {
        settings.powerSaveModeActive = enabled
        monitors.setPowerSaveMode(enabled)
        historyStore.recordEvent(TimelineEvent(
            severity: .info,
            category: .battery,
            title: enabled ? "Checking less often" : "Checking as usual again",
            message: reason
        ))
    }

    private func openBatterySettingsIfNeeded() {
        let now = Date()
        if let lastOpened = batterySettingsOpenedAt, now.timeIntervalSince(lastOpened) < 1800 {
            return
        }
        batterySettingsOpenedAt = now

        SystemSettings.open(.battery)
    }

    private func showLowBatteryAlert(metrics: BatteryMetrics, threshold: Double) {
        let levelText = String(format: "%.0f", metrics.chargePercent)
        let thresholdText = String(format: "%.0f", threshold)

        var details = "Battery level is \(levelText)% (threshold \(thresholdText)%)."
        if let remaining = metrics.timeRemaining {
            details += "\nEstimated time remaining: \(formatRemainingTime(remaining))."
        }
        details += "\nPlug in your charger soon."

        NSApp.activate(ignoringOtherApps: true)

        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "Low Battery"
        alert.informativeText = details
        alert.addButton(withTitle: "Dismiss")
        alert.runModal()
    }

    private func showBlockingAlert(severity: TimelineSeverity, title: String, message: String) {
        DispatchQueue.main.async {
            NSApp.activate(ignoringOtherApps: true)

            let alert = NSAlert()
            alert.alertStyle = (severity == .critical) ? .critical : .warning
            alert.messageText = title
            alert.informativeText = message
            alert.addButton(withTitle: "Dismiss")
            alert.runModal()
        }
    }

    private func formatRemainingTime(_ seconds: TimeInterval) -> String {
        let totalMinutes = max(0, Int(seconds / 60))
        let hours = totalMinutes / 60
        let minutes = totalMinutes % 60

        if hours > 0 {
            return "\(hours)h \(minutes)m"
        }
        return "\(minutes)m"
    }
}
