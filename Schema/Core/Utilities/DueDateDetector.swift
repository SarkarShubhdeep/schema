//
//  DueDateDetector.swift
//  Schema
//
//  Finds a due date typed in plain words in a new task's title (#136):
//  "workout today 5 pm", "pay rent friday", "dentist dec 4", "call mom
//  @tomorrow". Uses the system's date detector, the one Mail and Notes use,
//  and works out whether a time was actually written: "today" is a whole
//  day, "today 5 pm" is timed.
//

import Foundation

struct DueDateMatch: Equatable {
    /// Where the phrase sits in the text, in UTF-16 units (for highlighting).
    let range: NSRange
    /// The phrase as typed, e.g. "today 5 pm".
    let phrase: String
    let due: TaskDue

    /// The text with the phrase (and a word like "at" or "on" before it) taken out.
    func removing(from text: String) -> String {
        let ns = text as NSString
        guard NSMaxRange(range) <= ns.length else { return text }
        return DueDateDetector.collapse(ns.replacingCharacters(in: range, with: " "))
    }
}

enum DueDateDetector {
    private static let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.date.rawValue)

    /// Written times: "5 pm", "5:30", "noon", "tonight", "at 3".
    private static let timePattern = try! NSRegularExpression(
        pattern: #"\b\d{1,2}(:\d{2})?\s*(a\.?m\.?|p\.?m\.?)|\b\d{1,2}:\d{2}\b|\bnoon\b|\bmidnight\b|\btonight\b|\bat\s+\d{1,2}\b|\bmorning\b|\bafternoon\b|\bevening\b"#,
        options: [.caseInsensitive]
    )

    /// Small words that belong to the date and go with it: "gym at 7am".
    private static let leadingWords: Set<String> = ["at", "on", "by", "due"]

    /// The first date phrase in `text`, skipping phrases the person dismissed.
    static func detect(
        in text: String,
        ignoring ignored: Set<String> = [],
        now: Date = .now,
        calendar: Calendar = .current
    ) -> DueDateMatch? {
        guard let detector, !text.isEmpty else { return nil }
        let ns = text as NSString
        // "@today" reads as a date too: look at the text with @ as a space
        // (same length, so ranges still line up).
        let searchable = ns.replacingOccurrences(of: "@", with: " ")

        for result in detector.matches(in: searchable, range: NSRange(location: 0, length: ns.length)) {
            guard let date = result.date else { continue }
            var range = result.range
            let phrase = ns.substring(with: range)
            if ignored.contains(phrase.lowercased()) { continue }
            // "today's plan" is about today, not due today.
            let end = NSMaxRange(range)
            if end < ns.length, ["'", "\u{2019}"].contains(ns.substring(with: NSRange(location: end, length: 1))) { continue }

            let hasTime = timePattern.firstMatch(in: phrase, range: NSRange(location: 0, length: (phrase as NSString).length)) != nil
            var due: TaskDue = hasTime ? .timed(date, calendar: calendar) : .allDay(date, calendar: calendar)
            // A time on its own that has passed today means tomorrow.
            if hasTime, isTimeOnly(phrase), date < now,
               let tomorrow = calendar.date(byAdding: .day, value: 1, to: due.day) {
                due = due.moved(to: tomorrow, calendar: calendar)
            }

            range = extendingLeading(range, in: ns)
            return DueDateMatch(range: range, phrase: phrase, due: due)
        }
        return nil
    }

    /// Grows the range back over an "@" or a word like "at" right before it.
    private static func extendingLeading(_ range: NSRange, in text: NSString) -> NSRange {
        var start = range.location
        if start > 0, text.substring(with: NSRange(location: start - 1, length: 1)) == "@" {
            start -= 1
        }
        let before = text.substring(to: start)
        let trimmed = before.replacingOccurrences(of: #"\s+$"#, with: "", options: .regularExpression)
        if let lastWord = trimmed.split(whereSeparator: \.isWhitespace).last,
           leadingWords.contains(lastWord.lowercased()) {
            start = (trimmed as NSString).length - (lastWord as NSString).length
        }
        return NSRange(location: start, length: NSMaxRange(range) - start)
    }

    private static func isTimeOnly(_ phrase: String) -> Bool {
        let ns = phrase as NSString
        let rest = timePattern.stringByReplacingMatches(in: phrase, range: NSRange(location: 0, length: ns.length), withTemplate: "")
            .replacingOccurrences(of: #"\bat\b"#, with: "", options: [.regularExpression, .caseInsensitive])
        return rest.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    static func collapse(_ text: String) -> String {
        text.split(whereSeparator: \.isWhitespace).joined(separator: " ")
    }
}
