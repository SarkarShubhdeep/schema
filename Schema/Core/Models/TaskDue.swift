//
//  TaskDue.swift
//  Schema
//
//  When a task is due (#136): a day, and optionally a time on that day.
//  A task with a day but no time is a whole-day task. It has no alert and
//  sorts after that day's timed tasks.
//
//  Stored in `reminderTime` without a schema change: a whole-day task is
//  saved at the very start of its day (00:00:00). A task timed for 12:00 AM
//  is saved one second later so the two never mix.
//

import Foundation

nonisolated struct TaskDue: Hashable {
    /// The start of the day the task is due.
    let day: Date
    /// Hour and minute on that day, or nil for a whole-day task.
    let time: DateComponents?

    var isAllDay: Bool { time == nil }

    static func allDay(_ date: Date, calendar: Calendar = .current) -> TaskDue {
        TaskDue(day: calendar.startOfDay(for: date), time: nil)
    }

    static func timed(_ date: Date, calendar: Calendar = .current) -> TaskDue {
        TaskDue(
            day: calendar.startOfDay(for: date),
            time: calendar.dateComponents([.hour, .minute], from: date)
        )
    }

    /// Reads a stored `reminderTime`.
    init?(storedDate: Date?, calendar: Calendar = .current) {
        guard let storedDate else { return nil }
        let day = calendar.startOfDay(for: storedDate)
        self.day = day
        self.time = storedDate == day ? nil : calendar.dateComponents([.hour, .minute], from: storedDate)
    }

    init(day: Date, time: DateComponents?) {
        self.day = day
        self.time = time
    }

    /// What goes in `reminderTime`.
    func storedDate(calendar: Calendar = .current) -> Date {
        guard let time else { return day }
        let date = calendar.date(bySettingHour: time.hour ?? 0, minute: time.minute ?? 0, second: 0, of: day) ?? day
        // 12:00 AM must not read back as a whole day.
        return date == day ? date.addingTimeInterval(1) : date
    }

    /// The same time of day on another day; a whole-day task stays whole-day.
    func moved(to date: Date, calendar: Calendar = .current) -> TaskDue {
        TaskDue(day: calendar.startOfDay(for: date), time: time)
    }

    /// Order everywhere tasks are sorted by date: earlier days first; within
    /// a day, timed tasks by time, then whole-day tasks.
    static func precedes(_ lhs: TaskDue, _ rhs: TaskDue) -> Bool {
        if lhs.day != rhs.day { return lhs.day < rhs.day }
        switch (lhs.time, rhs.time) {
        case (nil, nil): return false
        case (nil, _): return false
        case (_, nil): return true
        case let (l?, r?):
            return (l.hour ?? 0, l.minute ?? 0) < (r.hour ?? 0, r.minute ?? 0)
        }
    }
}

extension SchemaTask {
    /// When the task is due, read from `reminderTime`.
    var due: TaskDue? {
        TaskDue(storedDate: reminderTime)
    }

    /// Due on a day with no time: no alert, sorted after timed tasks.
    var isAllDay: Bool {
        due?.isAllDay ?? false
    }
}

extension Array where Element == SchemaTask {
    /// Sorted by when they are due (see `TaskDue.precedes`), keeping the
    /// incoming order between tasks due at the same moment and putting
    /// tasks with no date last.
    func sortedByDue() -> [SchemaTask] {
        let dues = map(\.due)
        return indices.sorted { a, b in
            switch (dues[a], dues[b]) {
            case let (l?, r?):
                if TaskDue.precedes(l, r) { return true }
                if TaskDue.precedes(r, l) { return false }
                return a < b
            case (.some, nil): return true
            case (nil, .some): return false
            case (nil, nil): return a < b
            }
        }
        .map { self[$0] }
    }
}
