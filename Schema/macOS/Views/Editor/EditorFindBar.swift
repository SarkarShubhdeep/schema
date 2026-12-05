//
//  EditorFindBar.swift
//  Schema
//
//  Find in page (#160) as a floating bar (#191): at the top right of the
//  page, under the header island, over the page rather than in it, like
//  Safari's and Notes' find bar. A rounded field with the count inside it,
//  Previous and Next, and Done.
//

import AppKit
import SwiftUI

struct EditorFindBar: View {
    @Bindable var find: EditorFind
    /// Done or Esc: the page selects the current match and takes the keyboard.
    let onDone: () -> Void

    @FocusState private var isFieldFocused: Bool

    var body: some View {
        HStack(spacing: 4) {
            field
            stepButton("chevron.up", label: "Previous match", help: "Previous (\u{21E7}\u{2318}G)", step: -1)
            stepButton("chevron.down", label: "Next match", help: "Next (\u{2318}G)", step: 1)
            Button(action: onDone) {
                Text("Done")
                    .font(.schema(12, weight: .medium))
                    .foregroundStyle(SchemaTheme.ink)
                    .padding(.horizontal, 10)
                    .frame(height: 26)
                    .background(Capsule().fill(SchemaTheme.island))
                    .contentShape(Capsule())
            }
            .buttonStyle(.plain)
            .help("Close (Esc)")
        }
        .padding(5)
        .background {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(SchemaTheme.surface)
                .shadow(color: .black.opacity(0.10), radius: 12, y: 4)
                .shadow(color: .black.opacity(0.06), radius: 1, y: 1)
        }
        .overlay {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .strokeBorder(SchemaTheme.line, lineWidth: 1)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Find in page")
        .onAppear { isFieldFocused = true }
        .onChange(of: find.openToken) { _, _ in focusAndSelectAll() }
    }

    private var field: some View {
        HStack(spacing: 6) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(SchemaTheme.inkFaint)
                .accessibilityHidden(true)
            TextField("Find in page", text: $find.query)
                .textFieldStyle(.plain)
                .font(.schema(13))
                .foregroundStyle(SchemaTheme.ink)
                .focused($isFieldFocused)
                // Return: next match; ⇧Return: the one before.
                .onSubmit {
                    let back = NSApp.currentEvent?.modifierFlags.contains(.shift) == true
                    find.step(back ? -1 : 1)
                    isFieldFocused = true
                }
                .onExitCommand(perform: onDone)
                .onChange(of: find.query) { _, _ in find.search() }
                .accessibilityLabel("Find in page")
            if !find.countText.isEmpty {
                Text(find.countText)
                    .font(.schema(11).monospacedDigit())
                    .foregroundStyle(SchemaTheme.inkMuted)
                    .lineLimit(1)
                    .fixedSize()
                    .accessibilityLabel(find.hasMatches ? "Match \(find.countText)" : find.countText)
            }
        }
        .padding(.horizontal, 10)
        .frame(width: 200, height: 26)
        .background(Capsule().fill(SchemaTheme.canvas))
        .overlay {
            Capsule().strokeBorder(isFieldFocused ? SchemaTheme.lineStrong : SchemaTheme.line, lineWidth: 1)
        }
    }

    private func stepButton(_ systemImage: String, label: String, help: String, step: Int) -> some View {
        Button {
            find.step(step)
        } label: {
            Image(systemName: systemImage)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(find.hasMatches ? SchemaTheme.inkMuted : SchemaTheme.inkFaint.opacity(0.6))
                .frame(width: 26, height: 26)
                .contentShape(Circle())
        }
        .buttonStyle(.plain)
        .disabled(!find.hasMatches)
        .help(help)
        .accessibilityLabel(label)
    }

    /// ⌘F again while the bar is open: back to the field, its text selected.
    private func focusAndSelectAll() {
        if isFieldFocused, let editor = NSApp.keyWindow?.firstResponder as? NSTextView {
            editor.selectAll(nil)
        } else {
            isFieldFocused = true
        }
    }
}

extension View {
    /// The floating Find in page bar over an editor page (#191), with ⌘F to
    /// open it and ⌘G / ⇧⌘G to step through matches while it is open.
    func editorFindBar(_ find: EditorFind, onDone: @escaping () -> Void) -> some View {
        modifier(EditorFindBarModifier(find: find, onDone: onDone))
    }
}

private struct EditorFindBarModifier: ViewModifier {
    let find: EditorFind
    let onDone: () -> Void

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .topTrailing) {
                if find.isOpen {
                    EditorFindBar(find: find, onDone: onDone)
                        // Just under the header island, at its right edge.
                        .padding(.top, FloatingHeaderPageMetrics.headerClearance + 12)
                        .padding(.trailing, 12)
                        .transition(.opacity.combined(with: .offset(y: -4)))
                }
            }
            .animation(SchemaMotion.fast, value: find.isOpen)
            .background {
                Group {
                    Button("Find in Page", action: find.open)
                        .keyboardShortcut("f", modifiers: .command)
                    Button("Find Next") { find.step(1) }
                        .keyboardShortcut("g", modifiers: .command)
                        .disabled(!find.isOpen)
                    Button("Find Previous") { find.step(-1) }
                        .keyboardShortcut("g", modifiers: [.command, .shift])
                        .disabled(!find.isOpen)
                }
                .hidden()
                .frame(width: 0, height: 0)
                .accessibilityHidden(true)
            }
    }
}
