//
//  TaskViewModel.swift
//  Schema
//

import Foundation
import SwiftData
import Observation
import OSLog

enum NewTaskPlacement: Equatable {
    case end
    case top
    case after(UUID)
}

@Observable
@MainActor
final class TaskViewModel {
    private let modelContext: ModelContext
    private let notificationService: any NotificationServiceProtocol
    private var undoStack: [TaskUndoAction] = []
    private let maxUndoCount = 30

    var quickEntryText = ""
    var canUndo: Bool { !undoStack.isEmpty }

    init(
        modelContext: ModelContext,
        notificationService: any NotificationServiceProtocol
    ) {
        self.modelContext = modelContext
        self.notificationService = notificationService
    }

    func tasks(
        for list: SchemaList?,
        from allTasks: [SchemaTask],
        sortOption: TaskSortOption = .manual,
        filterOption: TaskFilterOption = .all
    ) -> [SchemaTask] {
        guard let list else { return [] }

        var result: [SchemaTask]
        if list.isEverythingList {
            result = allTasks
        } else {
            result = allTasks.filter { $0.list?.id == list.id }
        }

        result = applyFilter(result, option: filterOption)
        let effectiveSort = RoutineSequenceOrdering.requiresManualSort(for: list, in: allTasks)
            ? .manual
            : sortOption
        return applySort(result, option: effectiveSort)
    }

    /// Open and done tasks from one pass (the list views need both).
    func partitionedTasks(
        for list: SchemaList?,
        from allTasks: [SchemaTask],
        sortOption: TaskSortOption = .manual,
        filterOption: TaskFilterOption = .all
    ) -> (open: [SchemaTask], done: [SchemaTask]) {
        var open: [SchemaTask] = []
        var done: [SchemaTask] = []
        for task in tasks(for: list, from: allTasks, sortOption: sortOption, filterOption: filterOption) {
            if task.isCompleted { done.append(task) } else { open.append(task) }
        }
        return (open, done)
    }

    @discardableResult
    func addTask(
        to list: SchemaList?,
        title: String,
        defaultWritableListID: UUID? = nil,
        lists: [SchemaList] = [],
        allTasks: [SchemaTask] = [],
        reminderTime: Date? = nil,
        placement: NewTaskPlacement = .end,
        recordUndo: Bool = true
    ) -> SchemaTask? {
        guard let list else { return nil }

        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        let targetList: SchemaList?
        if list.isEverythingList {
            if let defaultWritableListID,
               let preferred = lists.first(where: { $0.id == defaultWritableListID && $0.acceptsTasks }) {
                targetList = preferred
            } else {
                targetList = defaultWritableList(from: lists)
            }
        } else {
            targetList = list
        }

        guard let targetList else { return nil }

        let task = SchemaTask(title: trimmed, list: targetList, reminderTime: reminderTime)
        
        task.manualSortIndex = Self.sortIndex(for: placement, targetList: targetList, in: allTasks)

        modelContext.insert(task)
        save()
        quickEntryText = ""

        if recordUndo {
            pushUndo(.addedTask(task.id))
        }

        if reminderTime != nil, !task.isCompleted {
            Task { await setReminder(task, at: reminderTime) }
        }

        return task
    }

    func moveTask(_ task: SchemaTask, to list: SchemaList, allTasks: [SchemaTask]) {
        guard !list.isEverythingList, task.list?.id != list.id else { return }

        task.list = list

        let listTasks = allTasks.filter { $0.list?.id == list.id && $0.id != task.id }
        let maxIndex = listTasks.map(\.manualSortIndex).max() ?? 0
        task.manualSortIndex = maxIndex + 1

        save()
    }

    func isSequenceBlocked(_ task: SchemaTask, in allTasks: [SchemaTask]) -> Bool {
        RoutineSequenceOrdering.isBlocked(task, in: allTasks)
    }

    func canMoveTask(_ task: SchemaTask, in tasks: [SchemaTask]) -> Bool {
        RoutineSequenceOrdering.canMoveIndividually(task, in: tasks)
    }

    func isChainHead(_ task: SchemaTask, in tasks: [SchemaTask]) -> Bool {
        RoutineSequenceOrdering.isChainHead(task, in: tasks)
    }

    /// Rows that move together when `task` is dragged: a whole routine chain
    /// when dragging its head, otherwise just the task.
    func dragGroup(for task: SchemaTask, in displayedTasks: [SchemaTask]) -> [SchemaTask] {
        if RoutineSequenceOrdering.isChainHead(task, in: displayedTasks) {
            return RoutineSequenceOrdering.getChainMembers(startingFrom: task, in: displayedTasks)
        }
        return [task]
    }

    /// Insertion index (0...count) adjusted so a drop never lands inside a
    /// routine chain: if the row at `index` is a chain follower, slide past it.
    func validInsertionIndex(_ index: Int, in displayedTasks: [SchemaTask], excluding movingIDs: Set<UUID>) -> Int {
        var index = max(0, min(index, displayedTasks.count))
        while index < displayedTasks.count {
            let task = displayedTasks[index]
            if movingIDs.contains(task.id) || RoutineSequenceOrdering.canMoveIndividually(task, in: displayedTasks) {
                break
            }
            index += 1
        }
        return index
    }

    /// Moves `taskID` (and its chain, if it is a chain head) so it sits before
    /// the row currently at `insertionIndex` in `displayedTasks`
    /// (`displayedTasks.count` means "at the end").
    ///
    /// The displayed rows keep the same pool of `manualSortIndex` values; they
    /// are just reassigned in the new order. That keeps hidden rows (other
    /// lists, filtered-out or completed tasks) exactly where they were, which
    /// makes the result correct in the Everything view and under filters, and
    /// makes the manual order match what was on screen even if another sort
    /// was active when the drag started.
    @discardableResult
    func reorder(taskID: UUID, toInsertionIndex insertionIndex: Int, in displayedTasks: [SchemaTask]) -> Bool {
        guard let task = displayedTasks.first(where: { $0.id == taskID }),
              RoutineSequenceOrdering.canMoveIndividually(task, in: displayedTasks) else {
            return false
        }

        let group = dragGroup(for: task, in: displayedTasks)
        let movingIDs = Set(group.map(\.id))
        let target = validInsertionIndex(insertionIndex, in: displayedTasks, excluding: movingIDs)

        // Insertion point expressed in the list with the moving rows removed.
        let removedBefore = displayedTasks[..<target].filter { movingIDs.contains($0.id) }.count
        var newOrder = displayedTasks.filter { !movingIDs.contains($0.id) }
        newOrder.insert(contentsOf: group, at: target - removedBefore)

        return apply(newOrder, replacing: displayedTasks)
    }

    /// ⌥⇧↑ / ⌥⇧↓ (#157): moves the tasks in `taskIDs` one place up
    /// (`step` -1) or down (+1) among `displayedTasks`, together, as a drag
    /// would. A routine chain moves whole with its head and is stepped over
    /// whole. `sameGroup` says whether two tasks may trade places (the same
    /// section, and the same day when it is in due order); a task never
    /// moves past one it can't. Returns false when nothing moved.
    @discardableResult
    func move(taskIDs: Set<UUID>, by step: Int, in displayedTasks: [SchemaTask], sameGroup: (SchemaTask, SchemaTask) -> Bool) -> Bool {
        var moving: [SchemaTask] = []
        for task in displayedTasks where taskIDs.contains(task.id) && canMoveTask(task, in: displayedTasks) {
            for member in dragGroup(for: task, in: displayedTasks) where !moving.contains(where: { $0.id == member.id }) {
                moving.append(member)
            }
        }
        guard let first = moving.first, let last = moving.last, step != 0 else { return false }
        let movingIDs = Set(moving.map(\.id))
        let rest = displayedTasks.filter { !movingIDs.contains($0.id) }
        // Where the moving tasks sit among the others.
        let at = displayedTasks.prefix { $0.id != first.id }.filter { !movingIDs.contains($0.id) }.count
        let movable = { (task: SchemaTask) in self.canMoveTask(task, in: displayedTasks) }

        var target: Int
        if step < 0 {
            guard at > 0, sameGroup(rest[at - 1], first) else { return false }
            // Over a whole chain: back to its head.
            target = at - 1
            while target > 0, !movable(rest[target]) { target -= 1 }
        } else {
            guard at < rest.count, sameGroup(rest[at], last) else { return false }
            target = at + 1
            while target < rest.count, !movable(rest[target]) { target += 1 }
        }
        var newOrder = rest
        newOrder.insert(contentsOf: moving, at: target)
        return apply(newOrder, replacing: displayedTasks)
    }

    /// Gives `newOrder` the displayed rows' pool of manual sort slots.
    private func apply(_ newOrder: [SchemaTask], replacing displayedTasks: [SchemaTask]) -> Bool {
        guard newOrder.map(\.id) != displayedTasks.map(\.id) else { return false }

        var slots = displayedTasks.map(\.manualSortIndex).sorted()
        for index in slots.indices.dropFirst() where slots[index] <= slots[index - 1] {
            slots[index] = slots[index - 1] + 0.0001
        }

        for (task, slot) in zip(newOrder, slots) {
            task.manualSortIndex = slot
        }

        save()
        return true
    }

    func clearReminderTimes(for taskIDs: [UUID], in allTasks: [SchemaTask]) async {
        for taskID in taskIDs {
            guard let task = allTasks.first(where: { $0.id == taskID }) else { continue }
            await setReminder(task, at: nil)
        }
    }

    func toggleCompletion(_ task: SchemaTask, in allTasks: [SchemaTask], recordUndo: Bool = true) {
        if !task.isCompleted, isSequenceBlocked(task, in: allTasks) {
            return
        }

        if recordUndo {
            pushUndo(.toggledCompletion(taskID: task.id, wasCompleted: task.isCompleted, previousCompletedAt: task.completedAt))
        }

        task.setCompleted(!task.isCompleted)
        save()

        if task.isCompleted {
            notificationService.cancelReminder(for: task)
        } else if task.isRoutine, task.reminderTime != nil {
            Task { await rescheduleReminderIfNeeded(for: task) }
        }
    }

    @discardableResult
    func duplicateTasks(_ tasks: [SchemaTask], allTasks: [SchemaTask] = [], recordUndo: Bool = true) -> [SchemaTask] {
        var copies: [SchemaTask] = []

        for (index, task) in tasks.enumerated() {
            guard let list = task.list else { continue }

            let copy = SchemaTask(
                title: task.title,
                description: task.taskDescription,
                list: list,
                reminderTime: task.reminderTime,
                tags: task.tags,
                isRoutine: task.isRoutine,
                routineDays: task.routineDays,
                afterTaskID: nil
            )
            copy.isCompleted = task.isCompleted
            copy.completedAt = task.completedAt
            copy.createdAt = task.createdAt.addingTimeInterval(Double(index + 1) * 0.001)
            copy.manualSortIndex = task.manualSortIndex + 0.001 * Double(index + 1)
            modelContext.insert(copy)
            copies.append(copy)

            if recordUndo {
                pushUndo(.addedTask(copy.id))
            }
        }

        guard !copies.isEmpty else { return [] }

        save()

        for copy in copies where copy.reminderTime != nil && !copy.isCompleted {
            Task { await rescheduleReminderIfNeeded(for: copy) }
        }

        return copies
    }

    /// Deletes every task on a page that is being deleted (#42): reminders
    /// are cancelled and routine links into the page cleared. Undo history
    /// is dropped, since it may point at the page.
    func deleteTasks(onPage page: SchemaList) {
        for task in page.tasks {
            clearSequenceLinks(pointingTo: task.id)
            notificationService.cancelReminder(for: task)
            modelContext.delete(task)
        }
        undoStack.removeAll()
        save()
    }

    func deleteTask(_ task: SchemaTask, recordUndo: Bool = true) {
        if recordUndo {
            pushUndo(.deletedTask(TaskSnapshot(task: task)))
        }

        clearSequenceLinks(pointingTo: task.id)
        notificationService.cancelReminder(for: task)

        if task.isRoutine, let listID = task.list?.id {
            let descriptor = FetchDescriptor<SchemaTask>()
            if let remaining = try? modelContext.fetch(descriptor) {
                RoutineSequenceOrdering.persistOrder(in: remaining, forListID: listID)
            }
        }

        modelContext.delete(task)
        save()
    }

    func updateTitle(_ task: SchemaTask, title: String, recordUndo: Bool = true) {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }

        if recordUndo, trimmed != task.title {
            pushUndo(.updatedTitle(taskID: task.id, previousTitle: task.title))
        }

        task.title = trimmed
        save()
    }

    func updateDescription(_ task: SchemaTask, description: String?) {
        let trimmed = description?.trimmingCharacters(in: .whitespacesAndNewlines)
        task.taskDescription = trimmed?.isEmpty == true ? nil : trimmed
        save()
    }

    @discardableResult
    func applyDetailChanges(
        _ task: SchemaTask,
        title: String,
        description: String?,
        reminder: Date?,
        isRoutine: Bool,
        routineDays: [Int],
        afterTaskID: UUID?,
        allTasks: [SchemaTask]
    ) async -> RoutineSequenceValidationResult? {
        if let validationFailure = RoutineSequenceOrdering.validateProposedSequenceState(
            for: task.id,
            title: title,
            isRoutine: isRoutine,
            afterTaskID: afterTaskID,
            reminderTime: reminder,
            in: allTasks
        ) {
            return validationFailure
        }

        updateTitle(task, title: title, recordUndo: true)
        updateDescription(task, description: description)

        if !isRoutine {
            RoutineSequenceOrdering.detachFollowers(from: task.id, in: allTasks)
        }

        task.isRoutine = isRoutine
        task.routineDays = isRoutine ? routineDays : []
        task.afterTaskID = isRoutine ? afterTaskID : nil

        if let afterTaskID = task.afterTaskID,
           RoutineSequenceOrdering.wouldCreateCycle(taskID: task.id, afterTaskID: afterTaskID, in: allTasks) {
            task.afterTaskID = nil
        }

        if task.isRoutine, task.afterTaskID != nil, let listID = task.list?.id {
            RoutineSequenceOrdering.persistOrder(in: allTasks, forListID: listID)
        }

        save()
        await setReminder(task, at: reminder)
        return nil
    }

    func setReminder(_ task: SchemaTask, at date: Date?) async {
        task.reminderTime = date
        save()

        if date == nil {
            notificationService.cancelReminder(for: task)
            return
        }

        if task.isRoutine || date! > Date() {
            do {
                let authorized = try await notificationService.requestAuthorization()
                guard authorized else { return }
                try await notificationService.scheduleReminder(for: task)
            } catch {
                // The due date is saved either way; only the alert is missing.
                notificationLog.error("Failed to schedule a reminder: \(error.localizedDescription, privacy: .public)")
            }
        } else {
            notificationService.cancelReminder(for: task)
        }
    }

    func undo() {
        guard let action = undoStack.popLast() else { return }

        switch action {
        case .addedTask(let id):
            if let task = fetchTask(id: id) {
                deleteTask(task, recordUndo: false)
            }
        case .deletedTask(let snapshot):
            restoreTask(snapshot)
        case .toggledCompletion(let taskID, let wasCompleted, let previousCompletedAt):
            if let task = fetchTask(id: taskID) {
                task.isCompleted = wasCompleted
                task.completedAt = previousCompletedAt
                save()
                if wasCompleted {
                    Task { await rescheduleReminderIfNeeded(for: task) }
                } else {
                    notificationService.cancelReminder(for: task)
                }
            }
        case .updatedTitle(let taskID, let previousTitle):
            if let task = fetchTask(id: taskID) {
                task.title = previousTitle
                save()
            }
        }
    }

    private func restoreTask(_ snapshot: TaskSnapshot) {
        let list = snapshot.listID.flatMap { fetchList(id: $0) }
        let task = SchemaTask(
            title: snapshot.title,
            description: snapshot.taskDescription,
            list: list,
            reminderTime: snapshot.reminderTime,
            isRoutine: snapshot.isRoutine,
            routineDays: snapshot.routineDays,
            afterTaskID: snapshot.afterTaskID
        )
        task.id = snapshot.id
        task.isCompleted = snapshot.isCompleted
        task.completedAt = snapshot.completedAt
        task.createdAt = snapshot.createdAt
        task.manualSortIndex = snapshot.manualSortIndex
        modelContext.insert(task)
        save()

        if snapshot.reminderTime != nil, !snapshot.isCompleted {
            Task { await rescheduleReminderIfNeeded(for: task) }
        }
    }

    /// Where a new task goes in manual order. The New task row (#136) puts
    /// the first one at the top and each next one under the one before.
    private static func sortIndex(for placement: NewTaskPlacement, targetList: SchemaList, in allTasks: [SchemaTask]) -> Double {
        switch placement {
        case .end:
            let listTasks = allTasks.filter { $0.list?.id == targetList.id }
            return (listTasks.map(\.manualSortIndex).max() ?? 0) + 1
        case .top:
            return (allTasks.map(\.manualSortIndex).min() ?? 1) - 1
        case .after(let previousID):
            guard let previous = allTasks.first(where: { $0.id == previousID }) else {
                return sortIndex(for: .top, targetList: targetList, in: allTasks)
            }
            let next = allTasks.lazy.map(\.manualSortIndex).filter { $0 > previous.manualSortIndex }.min()
            return next.map { (previous.manualSortIndex + $0) / 2 } ?? previous.manualSortIndex + 1
        }
    }

    private func rescheduleReminderIfNeeded(for task: SchemaTask) async {
        guard let reminderTime = task.reminderTime, !task.isCompleted else { return }
        guard task.isRoutine || reminderTime > Date() else { return }
        do {
            let authorized = try await notificationService.requestAuthorization()
            guard authorized else { return }
            try await notificationService.scheduleReminder(for: task)
        } catch {
            notificationLog.error("Failed to reschedule a reminder: \(error.localizedDescription, privacy: .public)")
        }
    }

    private func fetchTask(id: UUID) -> SchemaTask? {
        var descriptor = FetchDescriptor<SchemaTask>(
            predicate: #Predicate<SchemaTask> { $0.id == id }
        )
        descriptor.fetchLimit = 1
        return try? modelContext.fetch(descriptor).first
    }

    private func fetchList(id: UUID) -> SchemaList? {
        var descriptor = FetchDescriptor<SchemaList>(
            predicate: #Predicate<SchemaList> { $0.id == id }
        )
        descriptor.fetchLimit = 1
        return try? modelContext.fetch(descriptor).first
    }

    private func pushUndo(_ action: TaskUndoAction) {
        undoStack.append(action)
        if undoStack.count > maxUndoCount {
            undoStack.removeFirst(undoStack.count - maxUndoCount)
        }
    }

    private func defaultWritableList(from lists: [SchemaList]) -> SchemaList? {
        lists.first(where: \.acceptsTasks)
    }

    private func applyFilter(_ tasks: [SchemaTask], option: TaskFilterOption) -> [SchemaTask] {
        switch option {
        case .all:
            return tasks
        case .withReminder:
            return tasks.filter { $0.reminderTime != nil }
        case .withoutReminder:
            return tasks.filter { $0.reminderTime == nil }
        }
    }

    private func applySort(_ tasks: [SchemaTask], option: TaskSortOption) -> [SchemaTask] {
        switch option {
        case .manual:
            return applyManualSort(tasks)
        case .createdAt:
            return tasks.sorted(byKey: \.createdAt) { $0 > $1 }
        case .reminderTime:
            // Timed tasks by time, then that day's whole-day tasks (#136).
            return tasks.sorted(byKey: \.createdAt) { $0 < $1 }.sortedByDue()
        case .alphabetical:
            return tasks.sorted(byKey: \.title) {
                $0.localizedCaseInsensitiveCompare($1) == .orderedAscending
            }
        }
    }

    private func applyManualSort(_ tasks: [SchemaTask]) -> [SchemaTask] {
        let hasChains = tasks.contains { $0.isRoutine && $0.afterTaskID != nil }
        
        if !hasChains {
            return tasks.sorted(byKey: \.manualSortIndex) { $0 < $1 }
        }
        
        let sortedByIndex = tasks.sorted(byKey: \.manualSortIndex) { $0 < $1 }
        let taskByID = Dictionary(uniqueKeysWithValues: tasks.map { ($0.id, $0) })
        let taskIDs = Set(taskByID.keys)
        var placed = Set<UUID>()
        var ordered: [SchemaTask] = []
        
        for task in sortedByIndex {
            guard !placed.contains(task.id) else { continue }
            
            if task.isRoutine,
               let afterID = task.afterTaskID,
               taskIDs.contains(afterID) {
                continue
            }
            
            if task.isRoutine, RoutineSequenceOrdering.isChainHead(task, in: tasks) {
                let chain = RoutineSequenceOrdering.getChainMembers(startingFrom: task, in: tasks)
                for chainTask in chain {
                    if !placed.contains(chainTask.id) {
                        ordered.append(chainTask)
                        placed.insert(chainTask.id)
                    }
                }
            } else {
                ordered.append(task)
                placed.insert(task.id)
            }
        }
        
        for task in sortedByIndex where !placed.contains(task.id) {
            ordered.append(task)
            placed.insert(task.id)
        }
        
        return ordered
    }

    private func clearSequenceLinks(pointingTo taskID: UUID) {
        let descriptor = FetchDescriptor<SchemaTask>()
        guard let tasks = try? modelContext.fetch(descriptor) else { return }

        for task in tasks where task.afterTaskID == taskID {
            task.afterTaskID = nil
        }
    }

    private func save() {
        do {
            try modelContext.save()
        } catch {
            assertionFailure("Failed to save tasks: \(error)")
        }
    }
}

extension Array where Element == SchemaTask {
    /// Sorts by a key read once per task. Reading a SwiftData property is
    /// far slower than comparing two values, and a comparison sort reads
    /// each key many times (#45).
    func sorted<Key>(byKey key: (SchemaTask) -> Key, by areInIncreasingOrder: (Key, Key) -> Bool) -> [SchemaTask] {
        map { (task: $0, key: key($0)) }
            .sorted { areInIncreasingOrder($0.key, $1.key) }
            .map(\.task)
    }
}
