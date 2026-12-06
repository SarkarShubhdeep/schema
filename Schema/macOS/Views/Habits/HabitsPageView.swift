//
//  HabitsPageView.swift
//  Schema
//
//  The Habits page (#193), under Tools: New habit (⌘T) and one card with a
//  row per habit and a square per day. Every habit is daily; each day is
//  done or not. Clicking a square flips it; clicking a name opens that
//  habit's year, and any number can be open. Right-click a habit to
//  rename, move or delete it.
//

import SwiftData
import SwiftUI

struct HabitsPageView: View {
    @Environment(\.modelContext) private var modelContext
    @Query(sort: \Habit.sortIndex) private var habits: [Habit]
    @Query private var doneDays: [HabitDay]

    @State private var isAdding = false
    /// Habits whose year is open.
    @State private var openIDs: Set<UUID> = []
    /// Habits whose year is drawn: the open ones and any still closing.
    @State private var drawnIDs: Set<UUID> = []
    @State private var renaming: Habit?
    @State private var newName = ""
    @State private var deleting: Habit?

    init() {
        // A year back is the most the card shows.
        let start = HabitDays.key(Calendar.current.date(byAdding: .day, value: -400, to: .now) ?? .distantPast)
        _doneDays = Query(filter: #Predicate<HabitDay> { $0.day >= start })
    }

    var body: some View {
        let today = Date.now
        let done = Dictionary(grouping: doneDays, by: \.habitID).mapValues { Set($0.map(\.day)) }
        let days = HabitDays.days(endingOn: today, count: HabitDays.shownDayCount(for: habits, today: today))
        let year = HabitDays.year(endingOn: today)
        FloatingHeaderPage {
            headerBar
        } content: {
            ScrollView {
                VStack(alignment: .leading, spacing: 24) {
                    header(done: done, today: today)
                    if habits.isEmpty {
                        emptyCard
                    } else {
                        HabitGrid(
                            habits: habits,
                            done: done,
                            days: days,
                            year: year,
                            openIDs: openIDs,
                            drawnIDs: drawnIDs,
                            onToggleYear: toggleYear,
                            onToggle: { habit, day in
                                HabitDays.toggle(habit, on: day, in: modelContext)
                            },
                            onRename: startRename,
                            onMove: move,
                            onDelete: { deleting = $0 }
                        )
                    }
                }
                .frame(maxWidth: ShellMetrics.contentWidth, alignment: .leading)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 32)
                .padding(.top, 24 + FloatingHeaderPageMetrics.contentInsets.top)
                .padding(.bottom, 56 + ShellMetrics.margin)
                .themedScrollBars()
            }
            .scrollIndicators(.automatic)
            .contentMargins(.top, FloatingHeaderPageMetrics.contentInsets.top, for: .scrollIndicators)
            .contentMargins(.bottom, ShellMetrics.margin, for: .scrollIndicators)
        }
        #if DEBUG
        .onAppear {
            if DemoData.isEnabled, DemoData.opensHabitYear, let first = habits.first {
                openIDs = [first.id]
                drawnIDs = [first.id]
            }
        }
        #endif
        .alert("Rename habit", isPresented: Binding(get: { renaming != nil }, set: { if !$0 { renaming = nil } })) {
            TextField("Name", text: $newName)
            Button("Rename") {
                let name = newName.trimmingCharacters(in: .whitespacesAndNewlines)
                if let habit = renaming, !name.isEmpty {
                    habit.name = name
                    try? modelContext.save()
                }
                renaming = nil
            }
            Button("Cancel", role: .cancel) { renaming = nil }
        }
        .confirmationDialog(
            "Delete \u{201C}\(deleting?.name ?? "")\u{201D}?",
            isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } })
        ) {
            Button("Delete habit", role: .destructive) {
                if let habit = deleting { delete(habit) }
                deleting = nil
            }
            Button("Cancel", role: .cancel) { deleting = nil }
        } message: {
            Text("Its days go with it. This can't be undone.")
        }
        #if DEBUG
        .task {
            guard DemoData.isEnabled, DemoData.opensNewHabit else { return }
            try? await Task.sleep(for: .milliseconds(600))
            isAdding = true
        }
        #endif
    }

    // MARK: Header

    private func header(done: [UUID: Set<Int>], today: Date) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(today.formatted(.dateTime.weekday(.wide).month(.wide).day()).uppercased())
                .font(.schemaLabel)
                .tracking(0.88)
                .foregroundStyle(SchemaTheme.inkMuted)
            Text("Habits")
                .font(.schemaDisplay)
                .foregroundStyle(SchemaTheme.ink)
            Text(summary(done: done, today: today))
                .font(.schema(13))
                .foregroundStyle(SchemaTheme.inkMuted)
        }
    }

    private func summary(done: [UUID: Set<Int>], today: Date) -> String {
        guard !habits.isEmpty else { return "Nothing to keep yet" }
        let key = HabitDays.key(today)
        let count = habits.filter { done[$0.id]?.contains(key) == true }.count
        return "\(count) of \(habits.count) done today"
    }

    /// The header island: where you are, then New habit.
    private var headerBar: some View {
        HeaderIsland {
            Breadcrumb("Tools", title: "Habits")
        } trailing: {
            Button {
                isAdding.toggle()
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: "plus").font(.system(size: 11, weight: .bold))
                    Text("New habit")
                    Text("⌘T").font(.schema(11, weight: .medium)).opacity(0.7)
                }
            }
            .buttonStyle(.schema(.primary))
            .keyboardShortcut("t", modifiers: .command)
            .help("New habit  ⌘T")
            .popover(isPresented: $isAdding, arrowEdge: .bottom) {
                NewHabitForm { name in
                    add(name)
                    isAdding = false
                } onCancel: {
                    isAdding = false
                }
            }
        }
    }

    private var emptyCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("No habits yet")
                .font(.schema(15, weight: .semibold))
            Text("Add one with New habit (⌘T). Every habit is daily: each day is either done or not.")
                .font(.schemaControl)
                .foregroundStyle(SchemaTheme.inkMuted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .schemaCard(padding: 18)
    }

    // MARK: Edits

    private func add(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let habit = Habit(name: trimmed, sortIndex: (habits.last?.sortIndex ?? 0) + 1)
        modelContext.insert(habit)
        try? modelContext.save()
    }

    /// Opens or closes a habit's year. It is drawn before it opens and
    /// until it has closed, so it slides in and out with the rows below it.
    private func toggleYear(_ habit: Habit) {
        let id = habit.id
        if openIDs.contains(id) {
            withAnimation(SchemaMotion.smooth) {
                _ = openIDs.remove(id)
            } completion: {
                if !openIDs.contains(id) { drawnIDs.remove(id) }
            }
        } else {
            drawnIDs.insert(id)
            withAnimation(SchemaMotion.smooth) { _ = openIDs.insert(id) }
        }
    }

    private func startRename(_ habit: Habit) {
        newName = habit.name
        renaming = habit
    }

    private func move(_ habit: Habit, by step: Int) {
        guard let index = habits.firstIndex(where: { $0.id == habit.id }),
              habits.indices.contains(index + step) else { return }
        let other = habits[index + step]
        (habit.sortIndex, other.sortIndex) = (other.sortIndex, habit.sortIndex)
        try? modelContext.save()
    }

    private func delete(_ habit: Habit) {
        openIDs.remove(habit.id)
        drawnIDs.remove(habit.id)
        HabitDays.delete(habit, in: modelContext)
    }
}

/// New habit (⌘T): just a name. Every habit is daily, from today.
private struct NewHabitForm: View {
    let onAdd: (String) -> Void
    let onCancel: () -> Void

    @State private var name = ""
    @State private var didAdd = false
    @FocusState private var isNameFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Text("NAME")
                    .font(.schemaLabel)
                    .tracking(0.88)
                    .foregroundStyle(SchemaTheme.inkMuted)
                TextField("What do you want to do every day?", text: $name)
                    .textFieldStyle(.plain)
                    .font(.schemaControl)
                    .padding(.horizontal, 14)
                    .frame(height: 36)
                    .background(Capsule(style: .continuous).fill(SchemaTheme.canvas))
                    .overlay(Capsule(style: .continuous).strokeBorder(SchemaTheme.lineStrong, lineWidth: 1))
                    .focused($isNameFocused)
                    .onSubmit(add)
                    .accessibilityLabel("Habit name")
            }
            Text("Every day, from today.")
                .font(.schemaCaption)
                .foregroundStyle(SchemaTheme.inkFaint)
            HStack(spacing: 8) {
                Spacer()
                Button("Cancel", action: onCancel)
                    .buttonStyle(.schema(.ghost))
                    .keyboardShortcut(.cancelAction)
                Button(action: add) {
                    HStack(spacing: 8) {
                        Text("Add")
                        Text("↩").font(.schema(11, weight: .medium)).opacity(0.7)
                    }
                }
                .buttonStyle(.schema(.primary))
                .keyboardShortcut(.defaultAction)
                .disabled(name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(16)
        .frame(width: 320)
        .background(SchemaTheme.surface)
        .onAppear { isNameFocused = true }
    }

    private func add() {
        // Return can reach both the field and the Add button: add once.
        guard !didAdd, !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return }
        didAdd = true
        onAdd(name)
    }
}
