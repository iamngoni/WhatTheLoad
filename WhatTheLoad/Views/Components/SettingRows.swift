//
//  WhatTheLoad
//  SettingRows.swift
//
//  Created by Ngonidzashe Mangudya on 02/01/2027.
//  Copyright (c) 2027 Codecraft Solutions.
//

import SwiftUI

struct SwitchRow: View {
    let title: String
    var note: String?
    @Binding var isOn: Bool

    init(_ title: String, note: String? = nil, isOn: Binding<Bool>) {
        self.title = title
        self.note = note
        _isOn = isOn
    }

    var body: some View {
        Toggle(isOn: $isOn) {
            HStack {
                Text(title)
                Spacer()
                if let note { Text(note).font(.system(size: 12)).foregroundStyle(Theme.inkSoft) }
            }
        }
        .toggleStyle(.switch)
        .controlSize(.mini)
        .tint(Theme.load1)
        .frame(minHeight: 30)
    }
}

struct SliderRow: View {
    let title: String
    @Binding var value: Double
    let range: ClosedRange<Double>
    var step = 1.0
    let format: (Double) -> String

    var body: some View {
        HStack(spacing: 8) {
            Text(title).foregroundStyle(Theme.inkSoft).lineLimit(1).frame(width: 112, alignment: .leading)
            Slider(value: Binding { value } set: { value = ($0 / step).rounded() * step }, in: range)
                .controlSize(.mini)
                .tint(Theme.load1)
                .accessibilityLabel(title)
                .accessibilityValue(format(value))
            Text(format(value)).fontWeight(.semibold).frame(width: 50, alignment: .trailing)
        }
        .frame(height: 28)
    }
}

struct HourRow: View {
    let title: String
    @Binding var hour: Double

    var body: some View {
        HStack {
            Text(title).foregroundStyle(Theme.inkSoft)
            Spacer()
            Picker(title, selection: Binding { Int(hour) } set: { hour = Double($0) }) {
                ForEach(0..<24, id: \.self) { Text(String(format: "%02d:00", $0)).tag($0) }
            }
            .labelsHidden()
            .controlSize(.small)
            .fixedSize()
        }
        .frame(height: 28)
    }
}
