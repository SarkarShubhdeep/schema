//
//  TaskRowView.swift
//  Schema
//

import SwiftUI

struct TaskRowView: View {
    @Bindable var task: SchemaTask
    let isHighlighted: Bool
    let isKeyboardSelected: Bool
    let isSequenceBlocked: Bool
    let showListTag: Bool
    var isLifted: Bool = false
    /// A narrow list (#162): the due date takes only the room it needs.
    var isCompact = false
    /// Return on the selected task (#136): the title becomes a field.
    var isEditingTitle = false
    var onRename: (String) -> Void = { _ in }
    var onCancelRename: () -> Void = {}
    let onToggle: () -> Void
    let onDelete: () -> Void
    let onSetReminder: (Date?) -> Void
    let onSelect: () -> Void
    let onDeselect: () -> Void
    let onOpenDetail: () -> Void

    @State private var showReminderPicker = false
    @State private var reminderDate = Date()
    @State private var isHovered = false
    @State private var draftTitle = ""
    @State private var isCancellingRename = false
    @FocusState private var isTitleFieldFocused: Bool

    private enum Metrics {
        static let reminderColumnWidth: CGFloat = 148
        static let reminderRowHeight: CGFloat = 16
        static let rowSpacing: CGFloat = 12
        /// Half the cap height of a 14pt title: from its baseline up to the
        /// middle of its first line.
        static let firstLineMiddle: CGFloat = 5
    }

    var body: some View {
        HStack(alignment: .taskFirstLine, spacing: Metrics.rowSpacing) {
            SchemaCheckbox(
                isChecked: task.isCompleted,
                isBlocked: isSequenceBlocked,
                label: task.title,
                hitPadding: 3,
                action: handleToggle
            )
            // The ring's middle lines up with the middle of the title's
            // first line, with or without a description (#147).
            .alignmentGuide(.taskFirstLine) { $0[VerticalAlignment.center] }
            .zIndex(1)

            titleColumn
                .alignmentGuide(.taskFirstLine) { $0[.firstTextBaseline] - Metrics.firstLineMiddle }
                .frame(maxWidth: .infinity, alignment: .leading)
                .contentShape(Rectangle())
                .rowClickHandling(onSingleClick: onSelect, onDoubleClick: onOpenDetail)

            trailingMetadata
                // Same baseline as the title.
                .alignmentGuide(.taskFirstLine) { $0[.firstTextBaseline] - Metrics.firstLineMiddle }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .background {
            // Clicks on padding/gaps land here; controls in front keep their own clicks.
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(rowBackground)
                .shadow(color: .black.opacity(isLifted ? 0.12 : 0), radius: 8, y: 2)
                .contentShape(Rectangle())
                .rowClickHandling(onSingleClick: onSelect, onDoubleClick: onOpenDetail)
        }
        .animation(SchemaMotion.fast, value: isHovered)
        .animation(SchemaMotion.fast, value: isLifted)
        .animation(SchemaMotion.fast, value: isHighlighted)
        .animation(SchemaMotion.fast, value: isKeyboardSelected)
        .onHover { isHovered = $0 }
        .schemaContextMenu(task.title) {
            SchemaMenuItem.action("Open as page", shortcut: "\u{21A9}", onOpenDetail)
            SchemaMenuItem.action("Set reminder\u{2026}", openReminderPicker)
            if task.reminderTime != nil {
                SchemaMenuItem.action("Remove reminder") { onSetReminder(nil) }
            }
            SchemaMenuItem.divider
            SchemaMenuItem.action("Delete task", shortcut: "\u{232B}", isDestructive: true, onDelete)
        }
        .popover(isPresented: $showReminderPicker) {
            reminderPickerContent
        }
    }

    private var titleColumn: some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .firstTextBaseline, spacing: 5) {
                if isEditingTitle {
                    titleField
                } else {
                    Text(task.title)
                        .font(.schemaTask)
                        // Done titles stay readable (inkMuted passes 4.5:1); the
                        // strikethrough carries the "done" meaning.
                        .foregroundStyle(task.isCompleted ? SchemaTheme.inkMuted : .primary)
                        .strikethrough(task.isCompleted, color: SchemaTheme.inkMuted)
                        .lineLimit(2)
                        .truncationMode(.tail)
                }

                if task.isRoutine {
                    Image(systemName: "repeat")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(
                            SchemaTheme.inkMuted
                        )
                        .help("Routine task")
                }
            }
            .animation(SchemaMotion.fast, value: task.isCompleted)

            if let description = task.displayDescription {
                Text(description)
                    .font(.schema(12))
                    .foregroundStyle(SchemaTheme.inkMuted)
                    .lineLimit(2)
            }
        }
    }

    /// The title as a field: Return saves, Esc puts it back, clicking
    /// elsewhere saves.
    private var titleField: some View {
        TextField("Task title", text: $draftTitle)
            .textFieldStyle(.plain)
            .font(.schemaTask)
            .foregroundStyle(SchemaTheme.ink)
            .focused($isTitleFieldFocused)
            .onSubmit { onRename(draftTitle) }
            .onKeyPress(.escape) {
                isCancellingRename = true
                onCancelRename()
                return .handled
            }
            .onAppear {
                draftTitle = task.title
                isCancellingRename = false
                isTitleFieldFocused = true
            }
            .onChange(of: isTitleFieldFocused) { _, focused in
                if !focused, !isCancellingRename { onRename(draftTitle) }
            }
            // Gone while still open (another page was picked): save, as a
            // click elsewhere would, so the list doesn't stay in "renaming"
            // and ignore its keys.
            .onDisappear {
                if !isCancellingRename { onRename(draftTitle) }
            }
            .accessibilityLabel("Task title")
    }

    @ViewBuilder
    private var trailingMetadata: some View {
        HStack(alignment: .center, spacing: Metrics.rowSpacing) {
            reminderColumn
            if showListTag, let list = task.list {
                listTag(for: list)
            }
        }
        .fixedSize(horizontal: true, vertical: false)
        .zIndex(1)
    }

    /// The due date, right-aligned in a column so times line up. In a
    /// narrow list (#162) the column is only as wide as its date, which is
    /// shortened, so the title gets the room.
    @ViewBuilder
    private var reminderColumn: some View {
        Group {
            if let reminderTime = task.reminderTime {
                Button(action: openReminderPicker) {
                    Text(ReminderFormatting.displayString(for: reminderTime, compact: isCompact))
                        .font(.schema(12).monospacedDigit())
                        .foregroundStyle(SchemaTheme.inkMuted)
                }
                .buttonStyle(.plain)
            } else if !isCompact {
                Color.clear
                    .frame(
                        width: Metrics.reminderColumnWidth,
                        height: Metrics.reminderRowHeight
                    )
            }
        }
        .frame(width: isCompact ? nil : Metrics.reminderColumnWidth, alignment: .trailing)
        .transition(.opacity)
    }

    private func listTag(for list: SchemaList) -> some View {
        SchemaChip(text: list.displayTagLabel)
            .transition(.opacity)
    }

    private var rowBackground: Color {
        if isLifted {
            return SchemaTheme.surface
        }
        if isHighlighted || isKeyboardSelected {
            return SchemaTheme.surfaceHover
        }
        if isHovered {
            return SchemaTheme.surfaceHover.opacity(0.6)
        }
        return .clear
    }

    private var reminderPickerContent: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Reminder")
                .font(.schema(13, weight: .semibold))

            DatePicker(
                "Reminder Time",
                selection: $reminderDate,
                in: Date()...,
                displayedComponents: [.date, .hourAndMinute]
            )
            .labelsHidden()

            HStack {
                Button("Cancel") {
                    showReminderPicker = false
                }

                if task.reminderTime != nil {
                    Button("Remove", role: .destructive) {
                        onSetReminder(nil)
                        showReminderPicker = false
                    }
                }

                Spacer()

                Button("Save") {
                    onSetReminder(reminderDate)
                    showReminderPicker = false
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding(16)
        .frame(width: 280)
    }

    private func handleToggle() {
        guard !isSequenceBlocked || task.isCompleted else { return }
        onDeselect()
        withAnimation(SchemaMotion.smooth) {
            onToggle()
        }
    }

    private func openReminderPicker() {
        onDeselect()
        reminderDate = task.reminderTime ?? Date().addingTimeInterval(3600)
        showReminderPicker = true
    }
}

private extension View {
    /// Single click selects immediately; a second click opens details. Using a
    /// simultaneous single tap avoids the delay `onTapGesture(count: 1)` would
    /// add while waiting to rule out a double click.
    func rowClickHandling(
        onSingleClick: @escaping () -> Void,
        onDoubleClick: @escaping () -> Void
    ) -> some View {
        self
            .onTapGesture(count: 2, perform: onDoubleClick)
            .simultaneousGesture(TapGesture().onEnded(onSingleClick))
    }
}

private extension VerticalAlignment {
    /// The middle of a task title's first line.
    enum TaskFirstLine: AlignmentID {
        static func defaultValue(in context: ViewDimensions) -> CGFloat { context[VerticalAlignment.center] }
    }

    static let taskFirstLine = VerticalAlignment(TaskFirstLine.self)
}
