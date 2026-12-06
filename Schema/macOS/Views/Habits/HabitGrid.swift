//
//  HabitGrid.swift
//  Schema
//
//  The Habits card (#193): a row per habit and a square per day, the
//  Pomodoro squares in the same greys. Dark is done, empty is not. Today
//  is the last column; older days scroll in from the left.
//

import SwiftUI

struct HabitGrid: View {
    let habits: [Habit]
    /// Done days by habit.
    let done: [UUID: Set<Int>]
    /// Oldest first, today last.
    let days: [Date]
    let selectedHabitID: UUID?
    /// Days back from today of the picked square; 0 is today.
    let selectedDayOffset: Int
    let onToggle: (Habit, Date) -> Void
    let onRename: (Habit) -> Void
    let onMove: (Habit, Int) -> Void
    let onDelete: (Habit) -> Void

    private static let cell: CGFloat = 18
    private static let gap: CGFloat = 5
    private static let rowHeight: CGFloat = 30
    private static let rowGap: CGFloat = 4
    private static let headerHeight: CGFloat = 26

    private let calendar = Calendar.current

    var body: some View {
        let today = days.last ?? .now
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 16) {
                names
                    .frame(width: 132, alignment: .leading)
                ScrollViewReader { proxy in
                    FadingHorizontalScroll(fade: 28, startsAtTrailingEdge: true) {
                        squares(today: today)
                    }
                    .onChange(of: selectedDayOffset) { _, offset in
                        withAnimation(SchemaMotion.fast) { proxy.scrollTo(days.count - 1 - offset) }
                    }
                }
                counts(today: today)
            }
            .background(alignment: .topLeading) { rowHighlights }

            HStack(spacing: 12) {
                Text("One square is one day. Click a square, or press Space on a habit, to mark it done or not.")
                    .font(.schema(12))
                    .foregroundStyle(SchemaTheme.inkMuted)
                Spacer(minLength: 8)
                HStack(spacing: 4) {
                    Text("Not done")
                    PomodoroSquare(level: 0, size: 12, radius: 3)
                    PomodoroSquare(level: 4, size: 12, radius: 3)
                    Text("Done")
                }
                .font(.schema(11, weight: .medium))
                .foregroundStyle(SchemaTheme.inkMuted)
                .fixedSize()
                .accessibilityHidden(true)
            }
        }
        .schemaCard(padding: 20)
    }

    // MARK: Columns

    private var names: some View {
        VStack(alignment: .leading, spacing: Self.rowGap) {
            Color.clear.frame(height: Self.headerHeight)
            ForEach(habits) { habit in
                Text(habit.name)
                    .font(.schema(13, weight: .medium))
                    .foregroundStyle(SchemaTheme.ink)
                    .lineLimit(1)
                    .truncationMode(.tail)
                    .frame(maxWidth: .infinity, minHeight: Self.rowHeight, maxHeight: Self.rowHeight, alignment: .leading)
                    .contentShape(Rectangle())
                    .help(habit.name)
                    .schemaContextMenu(habit.name) { menu(for: habit) }
            }
        }
    }

    private func squares(today: Date) -> some View {
        let todayKey = HabitDays.key(today, calendar: calendar)
        return VStack(alignment: .leading, spacing: Self.rowGap) {
            HStack(spacing: Self.gap) {
                ForEach(Array(days.enumerated()), id: \.offset) { index, day in
                    let isToday = index == days.count - 1
                    VStack(spacing: 0) {
                        Text(day.formatted(.dateTime.weekday(.narrow)))
                        Text(day.formatted(.dateTime.day()))
                    }
                    .font(.schema(10, weight: isToday ? .bold : .medium).monospacedDigit())
                    .foregroundStyle(isToday ? SchemaTheme.ink : SchemaTheme.inkFaint)
                    .frame(width: Self.cell, height: Self.headerHeight)
                    .fixedSize()
                    .id(index)
                }
            }
            .accessibilityHidden(true)
            ForEach(habits) { habit in
                let created = HabitDays.key(habit.createdAt, calendar: calendar)
                let isSelectedRow = habit.id == selectedHabitID
                HStack(spacing: Self.gap) {
                    ForEach(Array(days.enumerated()), id: \.offset) { index, day in
                        let key = HabitDays.key(day, calendar: calendar)
                        let offset = days.count - 1 - index
                        HabitSquare(
                            state: key < created ? nil : done[habit.id, default: []].contains(key),
                            ring: isSelectedRow && offset == selectedDayOffset ? .picked : (key == todayKey ? .today : .none)
                        ) {
                            onToggle(habit, day)
                        }
                        .help(key < created ? "" : "\(day.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())): \(done[habit.id, default: []].contains(key) ? "done" : "not done")")
                    }
                }
                .frame(height: Self.rowHeight)
            }
        }
        // Room for the today ring.
        .padding(.horizontal, 3)
    }

    private func counts(today: Date) -> some View {
        VStack(alignment: .trailing, spacing: Self.rowGap) {
            Color.clear.frame(width: 1, height: Self.headerHeight)
            ForEach(habits) { habit in
                let count = HabitDays.doneCount(habit, done: done[habit.id, default: []], today: today, calendar: calendar)
                Text("\(count.done) of \(count.of) \(count.of == 1 ? "day" : "days")")
                    .font(.schema(11).monospacedDigit())
                    .foregroundStyle(SchemaTheme.inkMuted)
                    .lineLimit(1)
                    .fixedSize()
                    .frame(height: Self.rowHeight)
                    .help("Days done in the last two weeks")
            }
        }
    }

    private var rowHighlights: some View {
        VStack(spacing: Self.rowGap) {
            Color.clear.frame(height: Self.headerHeight)
            ForEach(habits) { habit in
                RoundedRectangle(cornerRadius: 8, style: .continuous)
                    .fill(habit.id == selectedHabitID ? SchemaTheme.surfaceHover.opacity(0.6) : .clear)
                    .frame(height: Self.rowHeight)
            }
        }
        .padding(.horizontal, -8)
    }

    @SchemaMenuBuilder
    private func menu(for habit: Habit) -> [SchemaMenuItem] {
        let index = habits.firstIndex { $0.id == habit.id } ?? 0
        SchemaMenuItem.action("Rename", shortcut: "↩") { onRename(habit) }
        SchemaMenuItem.action("Move up", isDisabled: index == 0) { onMove(habit, -1) }
        SchemaMenuItem.action("Move down", isDisabled: index == habits.count - 1) { onMove(habit, 1) }
        SchemaMenuItem.divider
        SchemaMenuItem.action("Delete\u{2026}", shortcut: "⌘⌫", isDestructive: true) { onDelete(habit) }
    }
}

/// One day of one habit: done, not done, or nothing before the habit existed.
private struct HabitSquare: View {
    enum Ring { case none, today, picked }

    let state: Bool?
    let ring: Ring
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        if let isDone = state {
            Button(action: action) {
                PomodoroSquare(level: isDone ? 4 : 0)
                    .overlay {
                        if isHovered && !isDone {
                            RoundedRectangle(cornerRadius: 5, style: .continuous).fill(SchemaTheme.ink.opacity(0.12))
                        }
                    }
                    .padding(1.5)
                    .overlay {
                        if ring != .none {
                            RoundedRectangle(cornerRadius: 6.5, style: .continuous)
                                .strokeBorder(ring == .picked ? SchemaTheme.ink : SchemaTheme.lineStrong, lineWidth: 1.5)
                                .padding(-1.5)
                        }
                    }
                    .padding(-1.5)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { isHovered = $0 }
            .accessibilityLabel(isDone ? "Done" : "Not done")
        } else {
            Color.clear.frame(width: 18, height: 18)
        }
    }
}
