//
//  HabitGrid.swift
//  Schema
//
//  The Habits card (#193): a row per habit and a square per day, in
//  shades of ink. Dark is done, grey is missed. Today is the last column;
//  older days scroll in from the left. Clicking a name opens that habit's
//  year under its row; any number can be open, and opening or closing one
//  moves everything below it in the same motion.
//

import SwiftUI

struct HabitGrid: View {
    let habits: [Habit]
    /// Done days by habit.
    let done: [UUID: Set<Int>]
    /// Oldest first, today last.
    let days: [Date]
    let year: HabitDays.Year
    /// Habits whose year is open under their row.
    let openIDs: Set<UUID>
    /// Habits whose year is drawn: the open ones, and any still closing.
    let drawnIDs: Set<UUID>
    let onToggleYear: (Habit) -> Void
    let onToggle: (Habit, Date) -> Void
    let onRename: (Habit) -> Void
    let onMove: (Habit, Int) -> Void
    let onDelete: (Habit) -> Void

    private static let cell: CGFloat = 18
    private static let gap: CGFloat = 5
    private static let rowHeight: CGFloat = 30
    private static let rowGap: CGFloat = 4
    private static let headerHeight: CGFloat = 26
    private static let nameWidth: CGFloat = 132

    private let calendar = Calendar.current

    /// The width of all three columns, which an open year spans.
    @State private var width: CGFloat = 0

    var body: some View {
        let today = days.last ?? .now
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 16) {
                names
                    .frame(width: Self.nameWidth, alignment: .leading)
                    // Open years run across the other columns, above them.
                    .zIndex(1)
                FadingHorizontalScroll(fade: 28, startsAtTrailingEdge: true) {
                    squares
                }
                counts(today: today)
            }
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }

            HStack(spacing: 12) {
                Text("One square is one day. Click a square to mark it done or not.")
                    .font(.schema(12))
                    .foregroundStyle(SchemaTheme.inkMuted)
                Spacer(minLength: 8)
                HStack(spacing: 4) {
                    Text("Not done")
                    HabitSwatch(fill: HabitShade.missed)
                    HabitSwatch(fill: HabitShade.done)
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
                VStack(alignment: .leading, spacing: 0) {
                    HabitName(name: habit.name, isOpen: openIDs.contains(habit.id)) { onToggleYear(habit) }
                        .frame(width: Self.nameWidth, height: Self.rowHeight)
                        .schemaContextMenu(habit.name) { menu(for: habit) }
                    yearDrawer(for: habit)
                }
            }
        }
    }

    /// The year under a habit's row. It is always in the layout, at no
    /// height while closed, so the rows below move with it as it opens.
    private func yearDrawer(for habit: Habit) -> some View {
        ZStack(alignment: .top) {
            if drawnIDs.contains(habit.id) {
                HabitYearView(habit: habit, done: done[habit.id, default: []], year: year) { day in
                    onToggle(habit, day)
                }
                .frame(width: width)
                .transition(.identity)
            }
        }
        .frame(width: width, height: yearHeight(habit), alignment: .top)
        .clipped()
    }

    private func yearHeight(_ habit: Habit) -> CGFloat {
        openIDs.contains(habit.id) ? HabitYearView.height : 0
    }

    private var squares: some View {
        VStack(alignment: .leading, spacing: Self.rowGap) {
            HStack(spacing: Self.gap) {
                ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                    VStack(spacing: 0) {
                        Text(day.formatted(.dateTime.weekday(.narrow)))
                        Text(day.formatted(.dateTime.day()))
                    }
                    .font(.schema(10, weight: .medium).monospacedDigit())
                    .foregroundStyle(SchemaTheme.inkFaint)
                    .frame(width: Self.cell, height: Self.headerHeight)
                    .fixedSize()
                }
            }
            .accessibilityHidden(true)
            ForEach(habits) { habit in
                let created = HabitDays.key(habit.createdAt, calendar: calendar)
                let doneDays = done[habit.id, default: []]
                VStack(alignment: .leading, spacing: 0) {
                    HStack(spacing: Self.gap) {
                        ForEach(Array(days.enumerated()), id: \.offset) { _, day in
                            let key = HabitDays.key(day, calendar: calendar)
                            HabitSquare(kind: key < created ? .beforeStart : (doneDays.contains(key) ? .done : .missed)) {
                                onToggle(habit, day)
                            }
                            .help("\(day.formatted(.dateTime.weekday(.abbreviated).month(.abbreviated).day())): \(doneDays.contains(key) ? "done" : "not done")")
                        }
                    }
                    .frame(height: Self.rowHeight)
                    Color.clear.frame(width: 1, height: yearHeight(habit))
                }
            }
        }
    }

    private func counts(today: Date) -> some View {
        VStack(alignment: .trailing, spacing: Self.rowGap) {
            Color.clear.frame(width: 1, height: Self.headerHeight)
            ForEach(habits) { habit in
                let count = HabitDays.doneCount(habit, done: done[habit.id, default: []], today: today, calendar: calendar)
                VStack(alignment: .trailing, spacing: 0) {
                    Text("\(count.done) of \(count.of) \(count.of == 1 ? "day" : "days")")
                        .font(.schema(11).monospacedDigit())
                        .foregroundStyle(SchemaTheme.inkMuted)
                        .lineLimit(1)
                        .fixedSize()
                        .frame(height: Self.rowHeight)
                        .help("Days done in the last two weeks")
                    Color.clear.frame(width: 1, height: yearHeight(habit))
                }
            }
        }
    }

    @SchemaMenuBuilder
    private func menu(for habit: Habit) -> [SchemaMenuItem] {
        let index = habits.firstIndex { $0.id == habit.id } ?? 0
        SchemaMenuItem.action("Rename") { onRename(habit) }
        SchemaMenuItem.action("Move up", isDisabled: index == 0) { onMove(habit, -1) }
        SchemaMenuItem.action("Move down", isDisabled: index == habits.count - 1) { onMove(habit, 1) }
        SchemaMenuItem.divider
        SchemaMenuItem.action("Delete\u{2026}", isDestructive: true) { onDelete(habit) }
    }
}

/// A habit's name and its chevron: the button that opens and closes its year.
private struct HabitName: View {
    let name: String
    let isOpen: Bool
    let action: () -> Void

    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 5) {
                Text(name)
                    .font(.schema(13, weight: .medium))
                    .foregroundStyle(SchemaTheme.ink)
                    .lineLimit(1)
                    .truncationMode(.tail)
                Image(systemName: "chevron.down")
                    .font(.system(size: 8, weight: .bold))
                    .foregroundStyle(isHovered ? SchemaTheme.inkMuted : SchemaTheme.inkFaint)
                    .rotationEffect(.degrees(isOpen ? 180 : 0))
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .help(isOpen ? "Hide the year" : "Show the year")
        .accessibilityLabel(name)
        .accessibilityValue(isOpen ? "Year shown" : "Year hidden")
        .accessibilityHint("Shows or hides the year")
    }
}

/// The greys of a habit's days, all from ink so they hold in dark mode.
enum HabitShade {
    static let done = SchemaTheme.ink.opacity(0.88)
    /// A day that went by without it.
    static let missed = SchemaTheme.ink.opacity(0.18)
    /// A day that hasn't come yet.
    static let upcoming = SchemaTheme.ink.opacity(0.05)
}

private struct HabitSwatch: View {
    let fill: Color

    var body: some View {
        RoundedRectangle(cornerRadius: 3, style: .continuous).fill(fill).frame(width: 12, height: 12)
    }
}

/// One day of one habit. Days before the habit started are light and can
/// still be marked (#196); days to come can't be.
struct HabitSquare: View {
    enum Kind { case done, missed, beforeStart, upcoming }

    let kind: Kind
    var size: CGFloat = 18
    var radius: CGFloat = 5
    var action: () -> Void = {}

    @State private var isHovered = false

    var body: some View {
        switch kind {
        case .done, .missed, .beforeStart:
            Button(action: action) {
                RoundedRectangle(cornerRadius: radius, style: .continuous)
                    .fill(kind == .done ? HabitShade.done : (kind == .missed ? HabitShade.missed : HabitShade.upcoming))
                    .overlay {
                        if isHovered && kind != .done {
                            RoundedRectangle(cornerRadius: radius, style: .continuous).fill(SchemaTheme.ink.opacity(0.1))
                        }
                    }
                    .frame(width: size, height: size)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .onHover { isHovered = $0 }
            .accessibilityLabel(kind == .done ? "Done" : "Not done")
        case .upcoming:
            RoundedRectangle(cornerRadius: radius, style: .continuous)
                .fill(HabitShade.upcoming)
                .frame(width: size, height: size)
                .accessibilityHidden(true)
        }
    }
}
