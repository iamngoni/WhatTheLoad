//
//  WhatTheLoad
//  SystemSettings.swift
//
//  Created by Ngonidzashe Mangudya on 02/01/2027.
//  Copyright (c) 2027 Codecraft Solutions.
//

import AppKit

enum SystemSettings {
    enum Pane: String {
        case wifi = "com.apple.wifi-settings-extension"
        case battery = "com.apple.Battery-Settings.extension"
        case location = "com.apple.settings.PrivacySecurity.extension?Privacy_LocationServices"
    }

    static func open(_ pane: Pane) {
        guard let url = URL(string: "x-apple.systempreferences:\(pane.rawValue)") else { return }
        NSWorkspace.shared.open(url)
    }
}
