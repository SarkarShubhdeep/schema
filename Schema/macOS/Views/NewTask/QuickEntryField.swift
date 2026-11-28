//
//  QuickEntryField.swift
//  Schema
//
//  The text field in the New task row (#136). An AppKit field so a typed
//  date ("today 5 pm") can be highlighted in place, the way Reminders does,
//  and so Tab, Return, Esc and the arrows reach the row instead of moving
//  focus.
//

import AppKit
import SwiftUI

enum QuickEntryCommand {
    case submit
    case tab
    case escape
    case up
    case down
    /// Backspace with nothing left to delete.
    case deleteEmpty
}

struct QuickEntryField: NSViewRepresentable {
    @Binding var text: String
    var placeholder: String
    /// The date phrase to mark, in UTF-16 units.
    var highlight: NSRange?
    /// True while the row is being typed in; the field takes focus.
    var isEditing: Bool
    var onBeginEditing: () -> Void
    var onEndEditing: () -> Void
    /// Returns true when the command was used.
    var onCommand: (QuickEntryCommand) -> Bool

    static let font = NSFont.schemaText(15, weight: .medium)

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    func makeNSView(context: Context) -> QuickEntryTextField {
        let field = QuickEntryTextField()
        field.delegate = context.coordinator
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.font = Self.font
        field.textColor = NSColor(SchemaTheme.ink)
        field.usesSingleLineMode = true
        field.lineBreakMode = .byTruncatingTail
        field.cell?.isScrollable = true
        field.cell?.wraps = false
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        field.setAccessibilityLabel("New task")
        return field
    }

    func updateNSView(_ field: QuickEntryTextField, context: Context) {
        context.coordinator.parent = self
        if field.stringValue != text {
            field.stringValue = text
        }
        field.placeholderAttributedString = NSAttributedString(string: placeholder, attributes: [
            .font: Self.font,
            .foregroundColor: NSColor(SchemaTheme.inkFaint),
        ])
        field.wantsFocus = isEditing
        context.coordinator.applyHighlight(highlight, to: field)
    }

    final class Coordinator: NSObject, NSTextFieldDelegate {
        var parent: QuickEntryField

        init(_ parent: QuickEntryField) { self.parent = parent }

        func controlTextDidBeginEditing(_ notification: Notification) {
            // Tell SwiftUI after this AppKit callback, not during a view update.
            RunLoop.main.perform { [parent] in parent.onBeginEditing() }
        }

        func controlTextDidChange(_ notification: Notification) {
            guard let field = notification.object as? NSTextField else { return }
            parent.text = field.stringValue
        }

        func controlTextDidEndEditing(_ notification: Notification) {
            RunLoop.main.perform { [parent] in parent.onEndEditing() }
        }

        func control(_ control: NSControl, textView: NSTextView, doCommandBy selector: Selector) -> Bool {
            switch selector {
            case #selector(NSResponder.insertNewline(_:)):
                return parent.onCommand(.submit)
            case #selector(NSResponder.insertTab(_:)):
                // Never move focus out of the row with Tab.
                _ = parent.onCommand(.tab)
                return true
            case #selector(NSResponder.cancelOperation(_:)):
                return parent.onCommand(.escape)
            case #selector(NSResponder.moveUp(_:)):
                return parent.onCommand(.up)
            case #selector(NSResponder.moveDown(_:)):
                return parent.onCommand(.down)
            case #selector(NSResponder.deleteBackward(_:)):
                guard textView.string.isEmpty else { return false }
                return parent.onCommand(.deleteEmpty)
            default:
                return false
            }
        }

        /// Marks the date phrase: a tint and underline on the field
        /// editor's text (attributes only, so it never counts as typing),
        /// with typing kept plain so new letters don't pick the tint up.
        func applyHighlight(_ range: NSRange?, to field: NSTextField) {
            guard let editor = field.currentEditor() as? NSTextView,
                  let storage = editor.textStorage else { return }
            let full = NSRange(location: 0, length: storage.length)
            storage.beginEditing()
            storage.removeAttribute(.backgroundColor, range: full)
            storage.removeAttribute(.underlineStyle, range: full)
            if let range, NSMaxRange(range) <= storage.length {
                storage.addAttribute(.backgroundColor, value: NSColor(SchemaTheme.ink).withAlphaComponent(0.14), range: range)
                storage.addAttribute(.underlineStyle, value: NSUnderlineStyle.single.rawValue, range: range)
                storage.addAttribute(.underlineColor, value: NSColor(SchemaTheme.inkMuted), range: range)
            }
            storage.endEditing()
            editor.typingAttributes = [
                .font: QuickEntryField.font,
                .foregroundColor: NSColor(SchemaTheme.ink),
            ]
        }
    }
}

/// Takes focus when its row starts editing and gives it up when the row stops.
final class QuickEntryTextField: NSTextField {
    var wantsFocus = false {
        didSet { if wantsFocus != oldValue { syncFocus() } }
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        syncFocus()
    }

    private var isFocused: Bool {
        guard let editor = currentEditor() else { return false }
        return window?.firstResponder === editor
    }

    private func syncFocus() {
        // After the current layout pass: focus changes call back into SwiftUI.
        RunLoop.main.perform { [weak self] in
            guard let self, let window = self.window else { return }
            if self.wantsFocus, !self.isFocused {
                window.makeFirstResponder(self)
                // Caret at the end, not the whole draft selected.
                if let editor = self.currentEditor() {
                    editor.selectedRange = NSRange(location: (self.stringValue as NSString).length, length: 0)
                }
            } else if !self.wantsFocus, self.isFocused {
                window.makeFirstResponder(nil)
            }
        }
    }
}
