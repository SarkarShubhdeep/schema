//
//  TaskMoveKeysTests.swift
//  SchemaTests
//
//  ⌥⇧↑ / ⌥⇧↓ move the selected tasks one place (#157): together, within
//  their group, and over a routine chain as a whole.
//

import Foundation
import SwiftData
import Testing
@testable import Schema

@MainActor
struct TaskMoveKeysTests {
    let container: ModelContainer
    var context: ModelContext { container.mainContext }
    let viewModel: TaskViewModel
    let page: SchemaList

    init() throws {
        let schema = Schema(versionedSchema: SchemaCurrentVersion.self)
        container = try ModelContainer(
            for: schema,
            configurations: [ModelConfiguration(schema: schema, isStoredInMemoryOnly: true)]
        )
        viewModel = TaskViewModel(modelContext: container.mainContext, notificationService: NotificationService())
        page = SchemaList(title: "Inbox")
        container.mainContext.insert(page)
    }

    /// Tasks named by `titles`, in that manual order.
    private func tasks(_ titles: [String]) -> [SchemaTask] {
        titles.enumerated().map { index, title in
            let task = SchemaTask(title: title, list: page)
            task.manualSortIndex = Double(index)
            context.insert(task)
            return task
        }
    }

    private func order(_ tasks: [SchemaTask]) -> [String] {
        tasks.sorted { $0.manualSortIndex < $1.manualSortIndex }.map(\.title)
    }

    private func ids(_ tasks: [SchemaTask], _ titles: String...) -> Set<UUID> {
        Set(tasks.filter { titles.contains($0.title) }.map(\.id))
    }

    @Test func movesOneTaskUpAndDown() {
        let list = tasks(["A", "B", "C"])
        #expect(viewModel.move(taskIDs: ids(list, "B"), by: -1, in: list) { _, _ in true })
        #expect(order(list) == ["B", "A", "C"])
        let shown = list.sorted { $0.manualSortIndex < $1.manualSortIndex }
        #expect(viewModel.move(taskIDs: ids(list, "B"), by: 1, in: shown) { _, _ in true })
        #expect(order(list) == ["A", "B", "C"])
    }

    @Test func stopsAtTheEnds() {
        let list = tasks(["A", "B"])
        #expect(!viewModel.move(taskIDs: ids(list, "A"), by: -1, in: list) { _, _ in true })
        #expect(!viewModel.move(taskIDs: ids(list, "B"), by: 1, in: list) { _, _ in true })
        #expect(order(list) == ["A", "B"])
    }

    @Test func movesSeveralTogether() {
        let list = tasks(["A", "B", "C", "D"])
        #expect(viewModel.move(taskIDs: ids(list, "B", "C"), by: 1, in: list) { _, _ in true })
        #expect(order(list) == ["A", "D", "B", "C"])
    }

    @Test func staysInItsGroup() {
        let list = tasks(["A", "B", "C"])
        // A is in another section than B and C.
        let sameGroup = { (a: SchemaTask, b: SchemaTask) in (a.title == "A") == (b.title == "A") }
        #expect(!viewModel.move(taskIDs: ids(list, "B"), by: -1, in: list, sameGroup: sameGroup))
        #expect(viewModel.move(taskIDs: ids(list, "B"), by: 1, in: list, sameGroup: sameGroup))
        #expect(order(list) == ["A", "C", "B"])
    }

    @Test func stepsOverARoutineChainWhole() {
        let list = tasks(["A", "Head", "Follower", "D"])
        let head = list[1]
        let follower = list[2]
        head.isRoutine = true
        follower.isRoutine = true
        follower.afterTaskID = head.id
        // A moves down past the head and its follower in one step.
        #expect(viewModel.move(taskIDs: ids(list, "A"), by: 1, in: list) { _, _ in true })
        #expect(order(list) == ["Head", "Follower", "A", "D"])
        // The head takes its follower along.
        let shown = list.sorted { $0.manualSortIndex < $1.manualSortIndex }
        #expect(viewModel.move(taskIDs: ids(list, "Head"), by: 1, in: shown) { _, _ in true })
        #expect(order(list) == ["A", "Head", "Follower", "D"])
        // A follower on its own doesn't move.
        let again = list.sorted { $0.manualSortIndex < $1.manualSortIndex }
        #expect(!viewModel.move(taskIDs: ids(list, "Follower"), by: 1, in: again) { _, _ in true })
    }
}
