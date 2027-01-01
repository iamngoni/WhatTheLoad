//
//  WhatTheLoad
//  PanelParts.swift
//
//  Created by Ngonidzashe Mangudya on 02/01/2027.
//  Copyright (c) 2027 Codecraft Solutions.
//

import SwiftUI

enum GraphRange: String, CaseIterable, Identifiable {
    case minute = "1m", fiveMinutes = "5m", hour = "1h"
    var id: String { rawValue }
    var duration: TimeInterval {
        switch self {
        case .minute: 60
        case .fiveMinutes: 300
        case .hour: 3600
        }
    }
}

/// A few choices beside each other, such as how far back a graph goes.
struct ChoiceRow<Value: Hashable & Identifiable>: View {
    let label: String
    let values: [Value]
    let name: (Value) -> String
    @Binding var selection: Value

    var body: some View {
        HStack(spacing: 2) {
            ForEach(values) { value in
                let isSelected = value == selection
                Button { selection = value } label: {
                    Text(name(value))
                        .font(.system(size: 12, weight: isSelected ? .semibold : .regular))
                        .foregroundStyle(isSelected ? Theme.ink : Theme.inkSoft)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(isSelected ? Theme.selected : .clear, in: RoundedRectangle(cornerRadius: 6))
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(label)
    }
}

struct RangePicker: View {
    @Binding var range: GraphRange
    var body: some View {
        ChoiceRow(label: "Time shown", values: GraphRange.allCases, name: \.rawValue, selection: $range)
    }
}

/// The answer, then what it is about, then a control.
struct SectionHead<Detail: View, Control: View>: View {
    let answer: String
    @ViewBuilder let detail: Detail
    @ViewBuilder let control: Control

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(answer)
                .font(.system(size: 19, weight: .semibold))
                .tracking(-0.3)
                .foregroundStyle(Theme.ink)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)
            HStack {
                detail.foregroundStyle(Theme.inkSoft).lineLimit(1)
                Spacer(minLength: 8)
                control
            }
            .frame(minHeight: 30)
        }
    }
}

extension SectionHead where Detail == Text, Control == EmptyView {
    init(answer: String, detail: String) {
        self.init(answer: answer) { Text(detail) } control: { EmptyView() }
    }
}

extension View {
    func lineAbove() -> some View {
        overlay(alignment: .top) { Rectangle().fill(Theme.line).frame(height: 1) }
    }
}

struct BlockTitle<Note: View>: View {
    let title: String
    @ViewBuilder let note: Note

    var body: some View {
        HStack {
            Text(title).fontWeight(.semibold).accessibilityAddTraits(.isHeader)
            Spacer()
            note.font(.system(size: 12)).foregroundStyle(Theme.inkSoft)
        }
        .frame(height: 40)
        .lineAbove()
    }
}

extension BlockTitle where Note == Text {
    init(_ title: String, note: String = "") {
        self.init(title: title) { Text(note) }
    }
}

struct ValueRow: View {
    let label: String
    let value: String
    var color: Color = Theme.ink

    var body: some View {
        HStack {
            Text(label).foregroundStyle(Theme.inkSoft)
            Spacer(minLength: 8)
            Text(value).fontWeight(.semibold).foregroundStyle(color).lineLimit(1).truncationMode(.middle).textSelection(.enabled)
        }
        .frame(height: 26)
        .accessibilityElement(children: .combine)
    }
}

struct Fact: Identifiable {
    var id: String { label }
    let value: String
    let label: String
    var color: Color = Theme.ink
}

struct FactRow: View {
    let facts: [Fact]

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            ForEach(facts) { fact in
                VStack(alignment: .leading, spacing: 1) {
                    Text(fact.value).font(.system(size: 15, weight: .semibold)).foregroundStyle(fact.color)
                    Text(fact.label).font(.system(size: 12)).foregroundStyle(Theme.inkSoft)
                }
                .lineLimit(1)
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)
            }
        }
        .padding(.vertical, 10)
        .lineAbove()
    }
}

/// A coloured square, a name and a value, to read a graph or a bar with.
struct KeyRow: View {
    let color: Color
    let name: String
    var note: String?
    let value: String

    var body: some View {
        HStack(spacing: 8) {
            RoundedRectangle(cornerRadius: 3).fill(color).frame(width: 10, height: 10)
            Text(name).lineLimit(1).truncationMode(.middle)
            Spacer(minLength: 4)
            if let note { Text(note).font(.system(size: 12)).foregroundStyle(Theme.inkSoft) }
            Text(value).fontWeight(.semibold).fixedSize()
        }
        .frame(height: 24)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

struct RankedRow: View {
    let name: String
    let value: String
    let part: Double
    var color: Color = Theme.load1

    var body: some View {
        HStack(spacing: 8) {
            Text(name).lineLimit(1).truncationMode(.middle).frame(width: 110, alignment: .leading)
            GeometryReader { geometry in
                Capsule().fill(color)
                    .frame(width: max(3, geometry.size.width * min(max(part, 0), 1)), height: 6)
                    .frame(maxHeight: .infinity)
            }
            Text(value).fontWeight(.semibold).frame(width: 58, alignment: .trailing)
        }
        .frame(height: 26)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
    }
}

struct SplitBar: View {
    let parts: [(part: Double, color: Color)]
    var height: CGFloat = 8

    var body: some View {
        GeometryReader { geometry in
            HStack(spacing: 1) {
                ForEach(Array(parts.enumerated()), id: \.offset) { _, item in
                    item.color.frame(width: max(0, geometry.size.width * min(max(item.part, 0), 1) - 1))
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .frame(height: height)
        .background(Theme.line)
        .clipShape(Capsule())
        .accessibilityHidden(true)
    }
}

struct PanelButtonStyle: ButtonStyle {
    var isDestructive = false
    var fills = false
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 12, weight: .semibold))
            .foregroundStyle(isDestructive ? Theme.bad : Theme.ink)
            .lineLimit(1)
            .padding(.horizontal, 8)
            .frame(maxWidth: fills ? .infinity : nil)
            .frame(height: 26)
            .background(Theme.selected, in: RoundedRectangle(cornerRadius: 6))
            .opacity(isEnabled ? (configuration.isPressed ? 0.7 : 1) : 0.5)
            .contentShape(Rectangle())
    }
}

/// A rounded area for something that is open or asks a question.
struct InsetCard<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 2) { content }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.rail, in: RoundedRectangle(cornerRadius: 8))
            .overlay { RoundedRectangle(cornerRadius: 8).stroke(Theme.line) }
    }
}

struct ConfirmCard: View {
    let question: String
    let detail: String
    let keep: String
    let confirm: String
    let onKeep: () -> Void
    let onConfirm: () -> Void

    var body: some View {
        InsetCard {
            Text(question).fontWeight(.semibold).fixedSize(horizontal: false, vertical: true)
            SmallNote(detail)
            HStack(spacing: 8) {
                Button(keep, action: onKeep).buttonStyle(PanelButtonStyle(fills: true)).keyboardShortcut(.cancelAction)
                Button(confirm, action: onConfirm).buttonStyle(PanelButtonStyle(isDestructive: true, fills: true))
            }
            .padding(.top, 6)
        }
    }
}

struct SmallNote: View {
    let text: String
    init(_ text: String) { self.text = text }

    var body: some View {
        Text(text)
            .font(.system(size: 12))
            .foregroundStyle(Theme.inkSoft)
            .lineSpacing(2)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}
