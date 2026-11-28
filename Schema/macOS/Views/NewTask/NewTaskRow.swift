//
//  NewTaskRow.swift
//  Schema
//
//  The "New task" row at the top of a list (#136), in place of the add-task
//  bar. Click it or press N and type; Return adds the task and keeps the row
//  open for the next one. A date typed in words is highlighted: Tab sets it,
//  Return sets it too, Esc leaves it as words. Type @ and a page's name to
//  add to that page.
//

import SwiftUI

/// What the row hands over when a task is added.
struct NewTaskDraft {
    var title: String
    var due: TaskDue?
    var page: SchemaList?
}

struct NewTaskRow: View {
    @Binding var text: String
    @Binding var isEditing: Bool
    /// The page tasks go to unless @ names another; nil on views.
    let page: SchemaList?
    /// When a task is due if no date is typed: today on Today (#136).
    let defaultDue: TaskDue?
    let lists: [SchemaList]
    let onAdd: (NewTaskDraft) -> Void
    /// ↓ from the row: on to the first task.
    let onLeaveDown: () -> Void

    /// A date set with Tab, shown at the end of the row.
    @State private var acceptedDue: TaskDue?
    /// Date phrases Esc turned back into words.
    @State private var ignoredPhrases: Set<String> = []
    @State private var pageCandidateIndex = 0
    @State private var isHovered = false

    private var match: DueDateMatch? {
        DueDateDetector.detect(in: text, ignoring: ignoredPhrases)
    }

    private var mentions: ParsedAtMentions {
        AtMentionParser.preview(text, lists: lists)
    }

    /// Pages matching an @ being typed, when there is a choice to make.
    private var pageCandidates: [SchemaList] {
        let mentions = mentions
        guard mentions.activeListPrefix != nil else { return [] }
        return mentions.listCandidates
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            row
            if isEditing, !pageCandidates.isEmpty {
                pageSuggestions
                    .transition(.opacity)
            }
        }
        .animation(SchemaMotion.fast, value: pageCandidates.map(\.id))
        .onChange(of: text) { _, newText in
            // A dismissed phrase can be offered again once it's gone.
            ignoredPhrases = ignoredPhrases.filter { newText.lowercased().contains($0) }
            pageCandidateIndex = min(pageCandidateIndex, max(pageCandidates.count - 1, 0))
        }
        .onChange(of: isEditing) { _, editing in
            // Leaving the row (Esc, ↓, a click elsewhere) keeps what was
            // typed as a task, as Reminders does.
            guard !editing else { return }
            if !text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                submit()
            }
            acceptedDue = nil
            ignoredPhrases = []
        }
    }

    private var row: some View {
        HStack(alignment: .center, spacing: 12) {
            Group {
                if isEditing || !text.isEmpty {
                    Circle()
                        .strokeBorder(SchemaTheme.lineStrong, style: StrokeStyle(lineWidth: 1.5, dash: [2.5, 2.5]))
                } else {
                    Image(systemName: "plus")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(isHovered ? SchemaTheme.inkMuted : SchemaTheme.inkFaint)
                }
            }
            .frame(width: 18, height: 18)
            .padding(3)

            QuickEntryField(
                text: $text,
                placeholder: page.map { "New task in \($0.title)" } ?? (defaultDue == nil ? "New task" : "New task for today"),
                highlight: isEditing ? match?.range : nil,
                isEditing: isEditing,
                onBeginEditing: { if !isEditing { isEditing = true } },
                onEndEditing: endEditing,
                onCommand: handle
            )
            .frame(maxWidth: .infinity, minHeight: 20)

            trailing
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 11)
        .background {
            RoundedRectangle(cornerRadius: 12, style: .continuous)
                .fill(isEditing ? SchemaTheme.surfaceHover.opacity(0.6) : (isHovered ? SchemaTheme.surfaceHover.opacity(0.4) : .clear))
        }
        .contentShape(Rectangle())
        .onTapGesture { isEditing = true }
        // Clicking the row itself isn't a click outside it.
        .keepsSelectionOnClick()
        .onHover { isHovered = $0 }
        .animation(SchemaMotion.fast, value: isEditing)
        .animation(SchemaMotion.fast, value: isHovered)
        .help(isEditing ? "" : "New task  N")
    }

    /// The date the task will get: set with Tab, highlighted, or the view's.
    @ViewBuilder
    private var trailing: some View {
        if let acceptedDue {
            Button {
                self.acceptedDue = nil
            } label: {
                dueLabel(acceptedDue, isSet: true)
            }
            .buttonStyle(.plain)
            .help("Remove date")
        } else if isEditing, let match {
            HStack(spacing: 6) {
                dueLabel(match.due, isSet: false)
                SchemaKeyHint("⇥")
            }
            .help("Tab sets the date, Esc keeps it as words")
        } else if isEditing, let defaultDue {
            dueLabel(defaultDue, isSet: false)
        }
    }

    private func dueLabel(_ due: TaskDue, isSet: Bool) -> some View {
        HStack(spacing: 4) {
            Image(systemName: "calendar")
                .font(.system(size: 10, weight: .semibold))
            Text(ReminderFormatting.displayString(for: due))
                .font(.schemaMeta)
                .lineLimit(1)
        }
        .foregroundStyle(isSet ? SchemaTheme.ink : SchemaTheme.inkFaint)
        .fixedSize()
        .transition(.opacity)
    }

    private var pageSuggestions: some View {
        HStack(spacing: 6) {
            ForEach(Array(pageCandidates.prefix(6).enumerated()), id: \.element.id) { index, candidate in
                Button {
                    pageCandidateIndex = index
                    completePage(candidate)
                } label: {
                    Text(candidate.displayTagLabel)
                        .font(.schemaControl)
                        .foregroundStyle(index == pageCandidateIndex ? SchemaTheme.ink : SchemaTheme.inkMuted)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(Capsule().fill(index == pageCandidateIndex ? SchemaTheme.surfaceHover : .clear))
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
            SchemaKeyHint("⇥")
        }
        .padding(.leading, 45)
        .help("↑ ↓ choose a page, Tab picks it")
    }

    // MARK: Keys

    private func handle(_ command: QuickEntryCommand) -> Bool {
        switch command {
        case .submit:
            submit()
            return true
        case .tab:
            if !pageCandidates.isEmpty {
                completePage(pageCandidates[min(pageCandidateIndex, pageCandidates.count - 1)])
            } else if let match {
                acceptedDue = match.due
                text = match.removing(from: text)
            }
            return true
        case .escape:
            if let match {
                ignoredPhrases.insert(match.phrase.lowercased())
            } else {
                isEditing = false
            }
            return true
        case .up:
            guard pageCandidates.count > 1 else { return true }
            pageCandidateIndex = max(pageCandidateIndex - 1, 0)
            return true
        case .down:
            if pageCandidates.count > 1 {
                pageCandidateIndex = min(pageCandidateIndex + 1, pageCandidates.count - 1)
            } else {
                isEditing = false
                onLeaveDown()
            }
            return true
        case .deleteEmpty:
            guard acceptedDue != nil else { return false }
            acceptedDue = nil
            return true
        }
    }

    /// Replaces the @ being typed with the page's full name.
    private func completePage(_ candidate: SchemaList) {
        guard let prefix = mentions.activeListPrefix,
              let range = text.range(of: "@" + prefix, options: [.backwards, .caseInsensitive]) else { return }
        text.replaceSubrange(range, with: "@\(candidate.title) ")
        pageCandidateIndex = 0
    }

    /// Adds the typed task. Return keeps the row open for the next one.
    private func submit() {
        var title = text
        var due = acceptedDue
        if let match {
            due = match.due
            title = match.removing(from: title)
        }
        let committed = AtMentionParser.commit(title, lists: lists)
        let mentionedPage = committed.detectedList
        title = mentionedPage == nil ? title : committed.cleanTitle
        title = title.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !title.isEmpty else { return }

        onAdd(NewTaskDraft(title: title, due: due ?? defaultDue, page: mentionedPage ?? page))
        text = ""
        acceptedDue = nil
        ignoredPhrases = []
    }

    /// The field lost focus (a click elsewhere).
    private func endEditing() {
        if isEditing { isEditing = false }
    }
}
