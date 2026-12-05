//
//  ReminderFormatting.swift
//  Schema
//

import Foundation

enum ReminderFormatting {
    /// A task's due date beside its row: "5:00 PM" today, "Tomorrow 9:00 AM",
    /// "Dec 4, 3:00 PM". A whole-day task shows only its day: "Today",
    /// "Friday", "Dec 4" (#136).
    /// `compact` shortens weekdays ("Tue 10:00 AM"), for rows in a narrow window (#162).
    static func displayString(for date: Date, relativeTo now: Date = .now, compact: Bool = false) -> String {
        guard let due = TaskDue(storedDate: date) else { return "" }
        return displayString(for: due, relativeTo: now, compact: compact)
    }

    static func displayString(for due: TaskDue, relativeTo now: Date = .now, calendar: Calendar = .current, compact: Bool = false) -> String {
        let date = due.storedDate(calendar: calendar)
        let time = date.formatted(date: .omitted, time: .shortened)
        let day = dayString(for: due.day, relativeTo: now, calendar: calendar, compact: compact)

        if due.isAllDay { return day }
        if calendar.isDateInToday(due.day) { return time }
        return day.contains(",") || day.first?.isNumber == true || isMonthDay(due.day, relativeTo: now, calendar: calendar)
            ? "\(day), \(time)"
            : "\(day) \(time)"
    }

    /// "Today", "Tomorrow", "Yesterday", a weekday within the next week,
    /// else "Dec 4" (with the year when it isn't this year).
    static func dayString(for day: Date, relativeTo now: Date = .now, calendar: Calendar = .current, compact: Bool = false) -> String {
        if calendar.isDate(day, inSameDayAs: now) { return "Today" }
        if let tomorrow = calendar.date(byAdding: .day, value: 1, to: now), calendar.isDate(day, inSameDayAs: tomorrow) { return "Tomorrow" }
        if let yesterday = calendar.date(byAdding: .day, value: -1, to: now), calendar.isDate(day, inSameDayAs: yesterday) { return "Yesterday" }
        let startOfToday = calendar.startOfDay(for: now)
        if let days = calendar.dateComponents([.day], from: startOfToday, to: calendar.startOfDay(for: day)).day, days > 1, days < 7 {
            return day.formatted(.dateTime.weekday(compact ? .abbreviated : .wide))
        }
        let sameYear = calendar.component(.year, from: day) == calendar.component(.year, from: now)
        return sameYear
            ? day.formatted(.dateTime.month(.abbreviated).day())
            : day.formatted(.dateTime.month(.abbreviated).day().year())
    }

    private static func isMonthDay(_ day: Date, relativeTo now: Date, calendar: Calendar) -> Bool {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: now), to: day).day ?? 0
        return days >= 7 || days < -1
    }
}
