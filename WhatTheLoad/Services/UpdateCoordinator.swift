//
//  WhatTheLoad
//  UpdateCoordinator.swift
//
//  Created by Ngonidzashe Mangudya on 02/01/2027.
//  Copyright (c) 2027 Codecraft Solutions.
//

import AppKit
import Combine
import Sparkle

/// Where updates come from. Only release builds carry a feed and a key, so
/// development builds never replace themselves with a published version.
struct UpdateConfiguration {
    let feedURL: URL
    let publicKey: String

    init?(info: [String: Any]) {
        func value(_ key: String) -> String {
            ((info[key] as? String) ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        }
        let key = value("SUPublicEDKey")
        guard let url = URL(string: value("SUFeedURL")), url.scheme == "https",
              Data(base64Encoded: key)?.count == 32 else { return nil }
        feedURL = url
        publicKey = key
    }
}

/// Downloads updates in the background and installs them at a quiet moment.
///
/// Sparkle normally installs when the app quits, but a menu bar app can run
/// for weeks. A downloaded update is installed as soon as `canInstall` allows.
final class UpdateCoordinator: NSObject, ObservableObject, SPUUpdaterDelegate {
    static let shared = UpdateCoordinator()

    let isConfigured: Bool

    /// Reports whether relaunching now would interrupt the user.
    var canInstall: () -> Bool = { true }

    private var pendingInstallHandler: (() -> Void)?
    private var retryTimer: Timer?

    private lazy var controller = SPUStandardUpdaterController(
        startingUpdater: false,
        updaterDelegate: self,
        userDriverDelegate: nil
    )

    init(info: [String: Any] = Bundle.main.infoDictionary ?? [:]) {
        isConfigured = UpdateConfiguration(info: info) != nil
        super.init()
    }

    func start() {
        guard isConfigured else { return }
        controller.startUpdater()
    }

    var currentVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "—"
    }

    var updatesAutomatically: Bool {
        get {
            isConfigured
                && controller.updater.automaticallyChecksForUpdates
                && controller.updater.automaticallyDownloadsUpdates
        }
        set {
            guard isConfigured else { return }
            objectWillChange.send()
            controller.updater.automaticallyChecksForUpdates = newValue
            controller.updater.automaticallyDownloadsUpdates = newValue
        }
    }

    func checkForUpdates() {
        NSApp.activate(ignoringOtherApps: true)
        guard isConfigured else {
            let alert = NSAlert()
            alert.messageText = "Updates are unavailable in this build"
            alert.informativeText = "Install a release from GitHub to receive automatic updates."
            alert.runModal()
            return
        }
        controller.checkForUpdates(nil)
    }

    func updater(
        _ updater: SPUUpdater,
        willInstallUpdateOnQuit item: SUAppcastItem,
        immediateInstallationBlock immediateInstallHandler: @escaping () -> Void
    ) -> Bool {
        installWhenIdle(immediateInstallHandler)
        return true
    }

    func installWhenIdle(_ handler: @escaping () -> Void) {
        pendingInstallHandler = handler
        attemptPendingInstall()
        guard pendingInstallHandler != nil, retryTimer == nil else { return }
        retryTimer = Timer.scheduledTimer(withTimeInterval: 5, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.attemptPendingInstall() }
        }
    }

    func attemptPendingInstall() {
        guard let handler = pendingInstallHandler, canInstall() else { return }
        pendingInstallHandler = nil
        retryTimer?.invalidate()
        retryTimer = nil
        handler()
    }
}
