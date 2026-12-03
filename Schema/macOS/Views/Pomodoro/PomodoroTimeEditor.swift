//
//  PomodoroTimeEditor.swift
//  Schema
//
//  Edit time (#153): while a timer is paused, add minutes to the session
//  or break now on, or take them away, to line it up with something else.
//  Only this one changes; with the timer's breaks, a toggle gives the next
//  break the same change.
//

import SwiftUI

struct PomodoroTimeEditor: View {
    let timer: PomodoroTimer
    let onDone: () -> Void

    @Environment(PomodoroRunner.self) private var runner
    @State private var minutes = 5
    @State private var includingBreak = false
    @FocusState private var isFieldFocused: Bool

    var body: some View {
        let left = PomodoroEngine.remaining(timer, at: .now)
        VStack(alignment: .leading, spacing: 14) {
            Text("Edit time".uppercased())
                .font(.schemaLabel)
                .tracking(0.88)
                .foregroundStyle(SchemaTheme.inkMuted)

            HStack(spacing: 8) {
                SchemaIconButton(systemImage: "minus", label: "5 minutes less", size: 30, isFilled: true) { step(-5) }
                TextField("0", value: $minutes, format: .number.sign(strategy: .always(includingZero: false)))
                    .textFieldStyle(.plain)
                    .font(.schema(15, weight: .semibold).monospacedDigit())
                    .multilineTextAlignment(.center)
                    .frame(width: 64, height: 30)
                    .overlay(Capsule(style: .continuous).strokeBorder(SchemaTheme.lineStrong, lineWidth: 1))
                    .focused($isFieldFocused)
                    .onSubmit(apply)
                    .accessibilityLabel("Minutes to add, or take away with a minus sign")
                SchemaIconButton(systemImage: "plus", label: "5 minutes more", size: 30, isFilled: true) { step(5) }
                Text("min")
                    .font(.schemaControl)
                    .foregroundStyle(SchemaTheme.inkMuted)
            }

            Text(summary(left: left))
                .font(.schemaMeta)
                .foregroundStyle(SchemaTheme.inkMuted)
                .lineLimit(1)

            if showsBreakToggle {
                Toggle(isOn: $includingBreak) {
                    Text("Same change to the next break")
                        .font(.schemaControl)
                }
                .toggleStyle(.switch)
                .controlSize(.small)
                .tint(SchemaTheme.ink)
                .help("Off: the break keeps its \(timer.breakMinutes) min and starts on its own")
            }

            HStack(spacing: 8) {
                Spacer()
                Button("Cancel", action: onDone)
                    .buttonStyle(.schema(.ghost))
                    .keyboardShortcut(.cancelAction)
                Button("Apply", action: apply)
                    .buttonStyle(.schema(.primary))
                    .keyboardShortcut(.defaultAction)
                    .disabled(minutes == 0)
            }
        }
        .padding(16)
        .frame(width: 300)
        .background(SchemaTheme.surface)
        .onAppear { isFieldFocused = true }
    }

    private var showsBreakToggle: Bool {
        timer.phase == .focus && timer.breakMinutes > 0
    }

    /// What the change does, e.g. "15:00 left · session 65 min · break 10 min".
    private func summary(left: TimeInterval) -> String {
        let change = max(TimeInterval(minutes) * 60, min(0, PomodoroEngine.shortestPhase - left))
        let newLength = Int(((PomodoroEngine.currentLength(timer) + change) / 60).rounded())
        let what = timer.phase == .focus ? "session" : "break"
        var text = "\(PomodoroText.clock(left + change)) left · \(what) \(newLength) min"
        if showsBreakToggle, includingBreak {
            let breakSeconds = TimeInterval(PomodoroEngine.nextBreakMinutes(timer) + minutes) * 60
            text += " · break \(Int(max(PomodoroEngine.shortestPhase, breakSeconds) / 60)) min"
        }
        return text
    }

    private func step(_ amount: Int) {
        minutes += amount
    }

    private func apply() {
        guard minutes != 0 else { return }
        runner.changeTime(timer, by: minutes, includingBreak: showsBreakToggle && includingBreak)
        onDone()
    }
}
