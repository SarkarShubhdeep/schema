//
//  SmartView.swift
//  Schema
//
//  Today gathers the tasks due today from every page. (Upcoming was folded
//  into Everything in #136.)
//

import Foundation

enum SmartView: String, CaseIterable, Identifiable {
    case today

    var id: String { rawValue }

    var title: String {
        switch self {
        case .today: "Today"
        }
    }

    var systemImage: String {
        switch self {
        case .today: "sun.max"
        }
    }

    /// Today: open tasks due today, overdue, or routines that run today;
    /// plus tasks completed today.
    func includes(_ task: SchemaTask, now: Date = .now, calendar: Calendar = .schema()) -> Bool {
        includes(task, clock: TaskSectionClock(now: now, calendar: calendar), calendar: calendar)
    }

    /// Same, with the day boundaries worked out once for many tasks.
    func includes(_ task: SchemaTask, clock: TaskSectionClock, calendar: Calendar = .schema()) -> Bool {
        switch self {
        case .today:
            if task.isCompleted {
                return task.wasCompleted(onSameDayAs: clock.now, calendar: calendar)
            }
            return clock.section(for: task) == .today
        }
    }
}
