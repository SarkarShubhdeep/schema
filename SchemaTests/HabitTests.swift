//
//  HabitTests.swift
//  SchemaTests
//
//  Habits (#193): days as yyyymmdd, flipping a day, and what can't be flipped.
//

import Foundation
import SwiftData
import Testing
@testable import Schema

@MainActor
struct HabitTests {
    private let calendar = Calendar(identifier: .gregorian)

    private func date(_ year: Int, _ month: Int, _ day: Int) -> Date {
        calendar.date(from: DateComponents(year: year, month: month, day: day, hour: 12))!
    }

    private func context() throws -> ModelContext {
        let container = try ModelContainer(
            for: Schema(versionedSchema: SchemaCurrentVersion.self),
            configurations: ModelConfiguration(isStoredInMemoryOnly: true)
        )
        return ModelContext(container)
    }

    @Test func daysAreYearMonthDay() {
        #expect(HabitDays.key(date(2026, 12, 6), calendar: calendar) == 20261206)
        let days = HabitDays.days(endingOn: date(2026, 12, 6), count: 3, calendar: calendar)
        #expect(days.map { HabitDays.key($0, calendar: calendar) } == [20261204, 20261205, 20261206])
    }

    @Test func showsAtLeastTwoWeeksAndBackToTheOldestHabit() {
        let today = date(2026, 12, 6)
        #expect(HabitDays.shownDayCount(for: [], today: today, calendar: calendar) == 14)
        let old = Habit(name: "Read", createdAt: date(2026, 11, 1))
        #expect(HabitDays.shownDayCount(for: [old], today: today, calendar: calendar) == 36)
    }

    @Test func flipsADayAndBack() throws {
        let context = try context()
        let habit = Habit(name: "Walk", createdAt: date(2026, 12, 1))
        context.insert(habit)
        let today = date(2026, 12, 6)
        #expect(HabitDays.toggle(habit, on: today, today: today, in: context, calendar: calendar))
        #expect(try context.fetch(FetchDescriptor<HabitDay>()).map(\.day) == [20261206])
        HabitDays.toggle(habit, on: today, today: today, in: context, calendar: calendar)
        #expect(try context.fetch(FetchDescriptor<HabitDay>()).isEmpty)
    }

    @Test func markingADayBeforeTheStartMovesTheStartBack() throws {
        let context = try context()
        let habit = Habit(name: "Stretch", createdAt: date(2026, 12, 4))
        context.insert(habit)
        let today = date(2026, 12, 6)
        #expect(HabitDays.toggle(habit, on: date(2026, 12, 1), today: today, in: context, calendar: calendar))
        #expect(HabitDays.key(habit.createdAt, calendar: calendar) == 20261201)
        #expect(try context.fetch(FetchDescriptor<HabitDay>()).map(\.day) == [20261201])
        let count = HabitDays.doneCount(habit, done: [20261201], today: today, calendar: calendar)
        #expect(count.done == 1)
        #expect(count.of == 6)
    }

    @Test func leavesDaysAfterTodayAlone() throws {
        let context = try context()
        let habit = Habit(name: "Stretch", createdAt: date(2026, 12, 4))
        context.insert(habit)
        #expect(!HabitDays.toggle(habit, on: date(2026, 12, 7), today: date(2026, 12, 6), in: context, calendar: calendar))
        #expect(try context.fetch(FetchDescriptor<HabitDay>()).isEmpty)
    }

    @Test func countsTheLastTwoWeeksSinceItStarted() {
        let habit = Habit(name: "Stretch", createdAt: date(2026, 12, 2))
        let count = HabitDays.doneCount(habit, done: [20261202, 20261204, 20261206, 20261101], today: date(2026, 12, 6), calendar: calendar)
        #expect(count.done == 3)
        #expect(count.of == 5)
    }

    @Test func deletingAHabitTakesItsDays() throws {
        let context = try context()
        let keep = Habit(name: "Read", createdAt: date(2026, 12, 1))
        let drop = Habit(name: "Walk", createdAt: date(2026, 12, 1))
        context.insert(keep)
        context.insert(drop)
        let today = date(2026, 12, 6)
        HabitDays.toggle(keep, on: today, today: today, in: context, calendar: calendar)
        HabitDays.toggle(drop, on: today, today: today, in: context, calendar: calendar)
        HabitDays.delete(drop, in: context)
        #expect(try context.fetch(FetchDescriptor<Habit>()).map(\.name) == ["Read"])
        #expect(try context.fetch(FetchDescriptor<HabitDay>()).map(\.habitID) == [keep.id])
    }

    @Test func yearIsFiftyThreeWeeksFromMondayEndingToday() {
        // Sunday: the last week is full.
        let sunday = HabitDays.year(endingOn: date(2026, 12, 6), calendar: calendar)
        #expect(sunday.weeks.count == 53)
        #expect(sunday.weeks.allSatisfy { $0.count == 7 })
        let keys = sunday.weeks.joined().compactMap { $0 }.map { HabitDays.key($0, calendar: calendar) }
        #expect(keys.first == 20251201)
        #expect(keys.last == 20261206)
        #expect(keys.count == 371)
        #expect(sunday.months.first?.column == 0)
        #expect(sunday.months.dropFirst().first?.column == 5) // Monday, January 5
        // Wednesday: Thursday to Sunday are still to come.
        let wednesday = HabitDays.year(endingOn: date(2026, 12, 9), calendar: calendar)
        #expect(wednesday.weeks.last?.map { $0 != nil } == [true, true, true, false, false, false, false])
    }

    @Test func countsTheYearSinceItStartedOrTheWholeYear() {
        let year = HabitDays.year(endingOn: date(2026, 12, 6), calendar: calendar)
        let young = Habit(name: "Stretch", createdAt: date(2026, 12, 2))
        let count = HabitDays.yearCount(young, done: [20261202, 20261206, 20261130], in: year, calendar: calendar)
        #expect(count.done == 2)
        #expect(count.of == 5)
        #expect(count.since.map { HabitDays.key($0, calendar: calendar) } == 20261202)

        let old = Habit(name: "Read", createdAt: date(2024, 1, 1))
        let all = HabitDays.yearCount(old, done: [20251201, 20261206, 20251130], in: year, calendar: calendar)
        #expect(all.done == 2)
        #expect(all.of == 371)
        #expect(all.since == nil)
    }
}
