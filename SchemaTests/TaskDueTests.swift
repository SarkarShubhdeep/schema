//
//  TaskDueTests.swift
//  SchemaTests
//
//  Whole-day dates, due order and typed dates (#136).
//

import Foundation
import Testing
@testable import Schema

struct TaskDueTests {
    private let calendar = Calendar(identifier: .gregorian)
    /// Saturday, Nov 28, 2026, 1:00 PM.
    private var now: Date {
        calendar.date(from: DateComponents(year: 2026, month: 11, day: 28, hour: 13))!
    }

    @Test func aDayAloneIsWholeDay() {
        let due = TaskDue.allDay(now, calendar: calendar)
        let stored = due.storedDate(calendar: calendar)
        #expect(stored == calendar.startOfDay(for: now))
        #expect(TaskDue(storedDate: stored, calendar: calendar)?.isAllDay == true)
    }

    @Test func aTimeStaysTimedEvenAtMidnight() {
        let midnight = TaskDue(day: calendar.startOfDay(for: now), time: DateComponents(hour: 0, minute: 0))
        let read = TaskDue(storedDate: midnight.storedDate(calendar: calendar), calendar: calendar)
        #expect(read?.isAllDay == false)
        #expect(read?.time?.hour == 0)
    }

    @Test func timedTasksComeBeforeWholeDayOnesOnTheSameDay() {
        let day = calendar.startOfDay(for: now)
        let wholeDay = TaskDue(day: day, time: nil)
        let nine = TaskDue(day: day, time: DateComponents(hour: 9, minute: 0))
        let ten = TaskDue(day: day, time: DateComponents(hour: 22, minute: 0))
        let tomorrow = TaskDue(day: calendar.date(byAdding: .day, value: 1, to: day)!, time: DateComponents(hour: 8, minute: 0))
        let sorted = [wholeDay, tomorrow, ten, nine].sorted(by: TaskDue.precedes)
        #expect(sorted == [nine, ten, wholeDay, tomorrow])
    }

    @Test func sortedByDueKeepsOrderForTies() {
        let day = calendar.startOfDay(for: .now)
        let a = SchemaTask(title: "A", reminderTime: day)
        let b = SchemaTask(title: "B", reminderTime: day)
        let c = SchemaTask(title: "C", reminderTime: TaskDue(day: day, time: DateComponents(hour: 9, minute: 0)).storedDate())
        let none = SchemaTask(title: "None")
        #expect([none, a, b, c].sortedByDue().map(\.title) == ["C", "A", "B", "None"])
    }

    /// Manual keeps the order you set, dated or not (#185); due order is
    /// for the Due sort.
    @Test func manualOrderKeepsDatedTasksWhereTheyWere() {
        let day = calendar.startOfDay(for: .now)
        let wholeDay = SchemaTask(title: "Clothes", reminderTime: day)
        let five = SchemaTask(title: "Workout", reminderTime: TaskDue(day: day, time: DateComponents(hour: 17, minute: 0)).storedDate())
        let tasks = [wholeDay, five]
        #expect(TaskSection.group(tasks, ordersByDue: false).first?.tasks.map(\.title) == ["Clothes", "Workout"])
        #expect(TaskSection.group(tasks, ordersByDue: true).first?.tasks.map(\.title) == ["Workout", "Clothes"])
        #expect(TaskSection.groupByPage(tasks, pages: [], ordersByDue: false).first?.tasks.map(\.title) == ["Clothes", "Workout"])
        #expect(TaskSection.groupByPage(tasks, pages: []).first?.tasks.map(\.title) == ["Workout", "Clothes"])
    }

    @Test func rescheduleKeepsWholeDayTasksWholeDay() {
        let wholeDay = calendar.startOfDay(for: now)
        let moved = RescheduleOption.tomorrow.date(keepingTimeOf: wholeDay, now: now, calendar: calendar)
        #expect(moved.flatMap { TaskDue(storedDate: $0, calendar: calendar) }?.isAllDay == true)
    }

    // MARK: Typed dates

    @Test func todayAloneIsAWholeDay() throws {
        let match = try #require(DueDateDetector.detect(in: "workout today", now: now, calendar: calendar))
        #expect(match.due.isAllDay)
        #expect(match.removing(from: "workout today") == "workout")
    }

    @Test func todayWithATimeIsTimed() throws {
        let match = try #require(DueDateDetector.detect(in: "workout today 5 pm", now: now, calendar: calendar))
        #expect(match.due.time?.hour == 17)
        #expect(match.phrase.lowercased() == "today 5 pm")
        #expect(match.removing(from: "workout today 5 pm") == "workout")
    }

    @Test func anAtSignIsPartOfTheDate() throws {
        let match = try #require(DueDateDetector.detect(in: "call mom @tomorrow", now: now, calendar: calendar))
        #expect(match.due.isAllDay)
        #expect(match.removing(from: "call mom @tomorrow") == "call mom")
    }

    @Test func atBeforeATimeGoesWithIt() throws {
        let match = try #require(DueDateDetector.detect(in: "gym at 7pm", now: now, calendar: calendar))
        #expect(match.removing(from: "gym at 7pm") == "gym")
    }

    @Test func dismissedPhrasesAreLeftAlone() {
        #expect(DueDateDetector.detect(in: "workout today", ignoring: ["today"], now: now, calendar: calendar) == nil)
    }

    @Test func possessiveDaysAreNotDates() {
        #expect(DueDateDetector.detect(in: "review today's plan", now: now, calendar: calendar) == nil)
    }

    @Test func plainTitlesHaveNoDate() {
        #expect(DueDateDetector.detect(in: "read 5 pages", now: now, calendar: calendar) == nil)
    }

    // MARK: Shortcuts page

    @Test func shortcutSearchFindsActions() {
        let found = KeyboardShortcutCatalog.search("duplicate")
        #expect(found.flatMap(\.entries).map(\.keys) == ["⌘D"])
    }
}
