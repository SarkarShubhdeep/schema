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

    /// Marks the day done, or not done when it already was. Days before
    /// the habit existed and days after today don't change.
    @discardableResult
    static func toggle(_ habit: Habit, on date: Date, today: Date = .now, in context: ModelContext, calendar: Calendar = .current) -> Bool {
        let day = key(date, calendar: calendar)
        guard day >= key(habit.createdAt, calendar: calendar), day <= key(today, calendar: calendar) else { return false }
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

    /// Done days out of the last `window` days the habit existed, today included.
    static func doneCount(_ habit: Habit, done: Set<Int>, today: Date, window: Int = 14, calendar: Calendar = .current) -> (done: Int, of: Int) {
        let created = key(habit.createdAt, calendar: calendar)
        let keys = days(endingOn: today, count: window, calendar: calendar).map { key($0, calendar: calendar) }.filter { $0 >= created }
        return (keys.filter(done.contains).count, keys.count)
    }
}
