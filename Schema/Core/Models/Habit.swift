//
//  Habit.swift
//  Schema
//
//  Habits (#193, schema V9): things you mean to do every day. Each day is
//  either done or not; a done day is one HabitDay record, so marking a day
//  not done just deletes it. Days are stored as yyyymmdd numbers in the
//  calendar of the day you marked, so a trip across time zones doesn't
//  move them.
//

import Foundation
import SwiftData

@Model
final class Habit {
    var id: UUID = UUID()
    var name: String = ""
    var createdAt: Date = Date.now
    var sortIndex: Double = 0

    init(name: String, sortIndex: Double = 0, createdAt: Date = .now) {
        self.id = UUID()
        self.name = name
        self.sortIndex = sortIndex
        self.createdAt = createdAt
    }
}

/// A day a habit was done.
@Model
final class HabitDay {
    var id: UUID = UUID()
    var habitID: UUID = UUID()
    /// The day as yyyymmdd, e.g. 20261206.
    var day: Int = 0

    init(habitID: UUID, day: Int) {
        self.id = UUID()
        self.habitID = habitID
        self.day = day
    }
}

/// Days as yyyymmdd numbers, and the edits the Habits page makes.
enum HabitDays {
    static func key(_ date: Date, calendar: Calendar = .current) -> Int {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        return (parts.year ?? 0) * 10_000 + (parts.month ?? 0) * 100 + (parts.day ?? 0)
    }

    /// `count` days ending with `today`, oldest first.
    static func days(endingOn today: Date, count: Int, calendar: Calendar = .current) -> [Date] {
        let start = calendar.startOfDay(for: today)
        return (0..<max(count, 1)).reversed().compactMap { calendar.date(byAdding: .day, value: -$0, to: start) }
    }

    /// How many days the page shows: back to the oldest habit, at least two
    /// weeks and at most a year.
    static func shownDayCount(for habits: [Habit], today: Date, calendar: Calendar = .current) -> Int {
        let oldest = habits.map(\.createdAt).min() ?? today
        let span = (calendar.dateComponents([.day], from: calendar.startOfDay(for: oldest), to: calendar.startOfDay(for: today)).day ?? 0) + 1
        return min(max(span, 14), 366)
    }

    /// Marks the day done, or not done when it already was. Any past day
    /// can be marked (#196): marking one before the habit started moves its
    /// start back to that day. Days after today don't change.
    @discardableResult
    static func toggle(_ habit: Habit, on date: Date, today: Date = .now, in context: ModelContext, calendar: Calendar = .current) -> Bool {
        let day = key(date, calendar: calendar)
        guard day <= key(today, calendar: calendar) else { return false }
        if day < key(habit.createdAt, calendar: calendar) {
            habit.createdAt = calendar.startOfDay(for: date)
        }
        let habitID = habit.id
        let existing = (try? context.fetch(FetchDescriptor<HabitDay>(predicate: #Predicate { $0.habitID == habitID && $0.day == day }))) ?? []
        if existing.isEmpty {
            context.insert(HabitDay(habitID: habitID, day: day))
        } else {
            existing.forEach(context.delete)
        }
        try? context.save()
        return true
    }

    /// Removes the habit and every day it was done.
    static func delete(_ habit: Habit, in context: ModelContext) {
        let habitID = habit.id
        try? context.delete(model: HabitDay.self, where: #Predicate { $0.habitID == habitID })
        context.delete(habit)
        try? context.save()
    }

    /// A habit's year (#193): 53 week columns, Monday on top, ending with
    /// this week. Days after today are nil.
    struct Year: Equatable {
        struct Month: Equatable {
            let column: Int
            let name: String
        }

        let weeks: [[Date?]]
        let months: [Month]
    }

    static func year(endingOn today: Date, calendar: Calendar = .current) -> Year {
        let today = calendar.startOfDay(for: today)
        let weekdayIndex = (calendar.component(.weekday, from: today) + 5) % 7 // Monday = 0
        guard let thisMonday = calendar.date(byAdding: .day, value: -weekdayIndex, to: today),
              let firstMonday = calendar.date(byAdding: .day, value: -52 * 7, to: thisMonday) else {
            return Year(weeks: [], months: [])
        }
        var weeks: [[Date?]] = []
        var months: [Year.Month] = []
        var lastMonth = -1
        for column in 0..<53 {
            guard let monday = calendar.date(byAdding: .day, value: column * 7, to: firstMonday) else { continue }
            weeks.append((0..<7).map { row in
                calendar.date(byAdding: .day, value: row, to: monday).flatMap { $0 <= today ? $0 : nil }
            })
            let month = calendar.component(.month, from: monday)
            if month != lastMonth {
                // A partial first month gets no label, so it can't run into the next.
                if column > 0 || calendar.component(.day, from: monday) <= 7 {
                    months.append(Year.Month(column: column, name: calendar.shortMonthSymbols[month - 1]))
                }
                lastMonth = month
            }
        }
        return Year(weeks: weeks, months: months)
    }

    /// Done days out of the year's days the habit existed; `since` is the
    /// day it was created when that falls inside the year.
    static func yearCount(_ habit: Habit, done: Set<Int>, in year: Year, calendar: Calendar = .current) -> (done: Int, of: Int, since: Date?) {
        let created = key(habit.createdAt, calendar: calendar)
        let keys = year.weeks.joined().compactMap { $0 }.map { key($0, calendar: calendar) }.filter { $0 >= created }
        let first = year.weeks.first?.first.flatMap { $0 }.map { key($0, calendar: calendar) } ?? 0
        return (keys.filter(done.contains).count, keys.count, created > first ? habit.createdAt : nil)
    }

    /// Done days out of the last `window` days the habit existed, today included.
    static func doneCount(_ habit: Habit, done: Set<Int>, today: Date, window: Int = 14, calendar: Calendar = .current) -> (done: Int, of: Int) {
        let created = key(habit.createdAt, calendar: calendar)
        let keys = days(endingOn: today, count: window, calendar: calendar).map { key($0, calendar: calendar) }.filter { $0 >= created }
        return (keys.filter(done.contains).count, keys.count)
    }
}
