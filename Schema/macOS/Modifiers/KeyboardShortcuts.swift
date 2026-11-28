//
//  KeyboardShortcuts.swift
//  Schema
//

import SwiftUI

struct WorkspaceKeyboardShortcuts: ViewModifier {
    @Environment(WorkspaceState.self) private var workspace
    @Binding var isAddTaskExpanded: Bool

    let canUndo: Bool
    /// False while a page that is all text (a scratchpad) is shown: single
    /// keys like N and / are typing there, and ⌘Z undoes typing.
    var allowsSingleKeyShortcuts = true
    let onSelectNextList: () -> Void
    let onSelectPreviousList: () -> Void
    let onSelectEverythingList: () -> Void
    let onCreateList: () -> Void
    let onUndo: () -> Void

    func body(content: Content) -> some View {
        content
            .background(hiddenShortcutButtons)
    }

    /// N: start typing in the New task row (#136).
    private func openAddTask() {
        isAddTaskExpanded = true
    }

    @ViewBuilder
    private var hiddenShortcutButtons: some View {
        Group {
            if allowsSingleKeyShortcuts {
                Button("New Task", action: openAddTask)
                    .keyboardShortcut("n", modifiers: [])
                    .hidden()

                Button("Undo", action: onUndo)
                    .keyboardShortcut("z", modifiers: .command)
                    .disabled(!canUndo)
                    .hidden()

                Button("Select Everything List", action: onSelectEverythingList)
                    .keyboardShortcut("/", modifiers: [])
                    .hidden()
            }

            Button("Select Next List", action: onSelectNextList)
                .keyboardShortcut(.tab, modifiers: .control)
                .hidden()

            Button("Select Previous List", action: onSelectPreviousList)
                .keyboardShortcut(.tab, modifiers: [.control, .shift])
                .hidden()

            Button("New List", action: onCreateList)
                .keyboardShortcut("n", modifiers: .command)
                .hidden()
        }
        .frame(width: 0, height: 0)
        .accessibilityHidden(true)
        // The delete dialog owns the keyboard while it is open (Esc cancels it).
        .disabled(workspace.isConfirmingDelete)
    }
}

extension View {
    func workspaceKeyboardShortcuts(
        isAddTaskExpanded: Binding<Bool>,
        canUndo: Bool,
        allowsSingleKeyShortcuts: Bool = true,
        onSelectNextList: @escaping () -> Void,
        onSelectPreviousList: @escaping () -> Void,
        onSelectEverythingList: @escaping () -> Void,
        onCreateList: @escaping () -> Void,
        onUndo: @escaping () -> Void
    ) -> some View {
        modifier(
            WorkspaceKeyboardShortcuts(
                isAddTaskExpanded: isAddTaskExpanded,
                canUndo: canUndo,
                allowsSingleKeyShortcuts: allowsSingleKeyShortcuts,
                onSelectNextList: onSelectNextList,
                onSelectPreviousList: onSelectPreviousList,
                onSelectEverythingList: onSelectEverythingList,
                onCreateList: onCreateList,
                onUndo: onUndo
            )
        )
    }
}
