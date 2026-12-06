//
//  KeyboardShortcutCatalog.swift
//  Schema
//
//  Every keyboard shortcut in Schema, for the Keyboard shortcuts page in
//  Settings (#136). Read-only for now; changing them is #137.
//

import Foundation

struct ShortcutEntry: Identifiable, Equatable {
    let keys: String
    let action: String
    var id: String { group + "/" + action }
    let group: String
}

struct ShortcutGroup: Identifiable, Equatable {
    let title: String
    let entries: [ShortcutEntry]
    var id: String { title }
}

enum KeyboardShortcutCatalog {
    static let groups: [ShortcutGroup] = [
        group("Tasks", [
            ("N", "New task"),
            ("↑  ↓", "Move through tasks"),
            ("⇧↑  ⇧↓", "Select more tasks"),
            ("⌥⇧↑  ⌥⇧↓", "Move the selected tasks up or down"),
            ("↩", "Edit the title"),
            ("⇧↩", "Complete or reopen"),
            ("⌘↩", "Open as a page"),
            ("⌘D", "Duplicate"),
            ("⌫", "Delete"),
            ("⇧A", "Select all open tasks"),
            ("Esc", "Clear the selection"),
            ("⌘Z", "Undo"),
        ]),
        group("New task row", [
            ("↩", "Add the task, then type the next"),
            ("⇥", "Set the date you typed"),
            ("Esc", "Keep the date as words, or leave the row"),
            ("↓", "On to the first task"),
            ("@", "Add to another page"),
        ]),
        group("Task page", [
            ("⌥⌘↑  ⌥⌘↓", "Previous or next task"),
            ("Esc", "Back to the list"),
        ]),
        group("Getting around", [
            ("⌘K", "Search everything"),
            ("⇧⌘P", "Commands"),
            ("⌘[  ⌘]", "Back and forward"),
            ("⌃⇥  ⌃⇧⇥", "Next or previous page"),
            ("/", "Everything"),
            ("⌘N", "New page"),
            ("⌥⌘←", "Show or hide the sidebar"),
            ("⌥⌘→", "Show or hide the details panel"),
            ("⌘,", "Settings"),
        ]),
        group("Writing", [
            ("/", "Turn a line into a heading, list or to-do"),
            ("⌘↩", "Tick the to-do on this line, or make the line a to-do"),
            ("⌘A", "Select the line, then the whole page"),
            ("⌥⇧↑  ⌥⇧↓", "Move the block up or down"),
            ("⌘K", "Add or edit a link on selected text"),
            ("⌘F", "Find in the page; ↩ next, ⇧↩ previous"),
            ("@", "Mention a page, task or date"),
            ("⇧⌘C", "Copy the page as Markdown"),
        ]),
        group("Pomodoro", [
            ("Space", "Start or pause"),
            ("⌘T", "New timer"),
        ]),
        group("Habits", [
            ("⌘T", "New habit"),
            ("↑  ↓", "Pick a habit"),
            ("Space", "Mark the day done or not done"),
            ("←  →", "Move between days"),
            ("↩", "Show or hide the habit's year"),
            ("⌘⌫", "Delete the habit"),
        ]),
        group("Quick note", [
            ("⌃⌥N", "Write a note from any app"),
            ("⌘↩", "Save the note"),
        ]),
    ]

    /// Shortcuts whose keys or action contain every word typed.
    static func search(_ query: String) -> [ShortcutGroup] {
        let words = query.split(whereSeparator: \.isWhitespace).map(String.init)
        guard !words.isEmpty else { return [] }
        return groups.compactMap { group in
            let entries = group.entries.filter { entry in
                let haystack = [entry.action, entry.keys, group.title, "shortcut keyboard key"].joined(separator: " ")
                return words.allSatisfy { haystack.range(of: $0, options: [.caseInsensitive, .diacriticInsensitive]) != nil }
            }
            return entries.isEmpty ? nil : ShortcutGroup(title: group.title, entries: entries)
        }
    }

    private static func group(_ title: String, _ items: [(String, String)]) -> ShortcutGroup {
        ShortcutGroup(title: title, entries: items.map { ShortcutEntry(keys: $0.0, action: $0.1, group: title) })
    }
}
