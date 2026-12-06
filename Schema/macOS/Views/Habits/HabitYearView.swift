//
//  HabitYearView.swift
//  Schema
//
//  A habit's year (#193), opened by clicking its name: GitHub-style, a
//  column per week and a square per day, like the Pomodoro year but with
//  two shades only. Clicking a square flips that day, as in the row.
//

import SwiftUI

struct HabitYearView: View {
    let habit: Habit
    let done: Set<Int>
    let year: HabitDays.Year
    /// The picked day when this habit is selected.
    let pickedDay: Int?
    let onToggle: (Date) -> Void

    static let cell: CGFloat = 12
    static let gap: CGFloat = 3
    static let monthHeight: CGFloat = 16
    /// Everything it takes, so the grid can make room before it shows.
    static let height: CGFloat = 12 + monthHeight + gap + 7 * cell + 6 * gap + 10 + 16 + 16

    private let calendar = Calendar.current

    var body: some View {
        let created = HabitDays.key(habit.createdAt, calendar: calendar)
        let todayKey = year.weeks.joined().compactMap { $0 }.last.map { HabitDays.key($0, calendar: calendar) }
        VStack(alignment: .leading, spacing: 10) {
            HStack(alignment: .top, spacing: 6) {
                VStack(alignment: .leading, spacing: Self.gap) {
                    Color.clear.frame(height: Self.monthHeight)
                    ForEach(0..<7, id: \.self) { row in
                        Text(row == 0 ? "Mon" : (row == 2 ? "Wed" : (row == 4 ? "Fri" : "")))
                            .frame(height: Self.cell)
                    }
                }
                .font(.schema(11, weight: .medium))
                .foregroundStyle(SchemaTheme.inkMuted)
                .frame(width: 26, alignment: .leading)
                .accessibilityHidden(true)

                FadingHorizontalScroll(fade: 28, startsAtTrailingEdge: true) {
                    VStack(alignment: .leading, spacing: Self.gap) {
                        ZStack(alignment: .topLeading) {
                            ForEach(year.months, id: \.column) { month in
                                Text(month.name)
                                    .font(.schema(11, weight: .medium))
                                    .foregroundStyle(SchemaTheme.inkMuted)
                                    .fixedSize()
                                    .offset(x: CGFloat(month.column) * (Self.cell + Self.gap))
                            }
                        }
                        .frame(height: Self.monthHeight, alignment: .topLeading)
                        .accessibilityHidden(true)
                        HStack(alignment: .top, spacing: Self.gap) {
                            ForEach(Array(year.weeks.enumerated()), id: \.offset) { _, week in
                                VStack(spacing: Self.gap) {
                                    ForEach(0..<7, id: \.self) { row in
                                        square(week[row], created: created, todayKey: todayKey)
                                    }
                                }
                            }
                        }
                    }
                    // Room for the today ring.
                    .padding(.horizontal, 3)
                }
            }
            Text(countLine)
                .font(.schema(12))
                .foregroundStyle(SchemaTheme.inkMuted)
                .padding(.leading, 32)
        }
        .padding(.top, 12)
        .frame(height: Self.height, alignment: .top)
        .overlay(alignment: .bottom) {
            Rectangle().fill(SchemaTheme.line).frame(height: 1)
        }
    }

    @ViewBuilder
    private func square(_ day: Date?, created: Int, todayKey: Int?) -> some View {
        let key = day.map { HabitDays.key($0, calendar: calendar) }
        if let day, let key, key >= created {
            let isDone = done.contains(key)
            HabitSquare(
                state: isDone,
                ring: key == pickedDay ? .picked : (key == todayKey ? .today : .none),
                size: Self.cell,
                radius: 3
            ) {
                onToggle(day)
            }
            .help("\(day.formatted(date: .abbreviated, time: .omitted)): \(isDone ? "done" : "not done")")
        } else {
            Color.clear.frame(width: Self.cell, height: Self.cell)
        }
    }

    private var countLine: String {
        let count = HabitDays.yearCount(habit, done: done, in: year, calendar: calendar)
        let days = count.of == 1 ? "day" : "days"
        if let since = count.since {
            return "\(count.done) of \(count.of) \(days) done since \(since.formatted(.dateTime.month(.wide).day()))"
        }
        return "\(count.done) of \(count.of) \(days) done in the last year"
    }
}
