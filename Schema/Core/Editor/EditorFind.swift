//
//  EditorFind.swift
//  Schema
//
//  Find in page (#160) for one page's editor. The floating bar (#191)
//  reads and edits this; the editor does the finding and reports back the
//  current match and the count.
//

import Foundation
import Observation

@MainActor
@Observable
final class EditorFind {
    var isOpen = false
    var query = ""
    /// The current match, from 0; -1 when there is none.
    private(set) var index = -1
    private(set) var count = 0
    /// Changes on every ⌘F, so the bar takes the keyboard again when it is already open.
    private(set) var openToken = UUID()

    @ObservationIgnored weak var bridge: TipTapBridge?

    /// "2 of 5", "No results", or nothing before anything is typed (and
    /// while the bar fades out).
    var countText: String {
        guard isOpen, !query.isEmpty else { return "" }
        return count == 0 ? "No results" : "\(index + 1) of \(count)"
    }

    var hasMatches: Bool { count > 0 }

    /// ⌘F. The page answers with the selected words to start from.
    func open() {
        isOpen = true
        openToken = UUID()
        bridge?.openFind()
    }

    /// The query changed in the bar.
    func search() {
        bridge?.find(query)
    }

    /// Next (+1) or previous (-1) match.
    func step(_ step: Int) {
        guard isOpen, hasMatches else { return }
        bridge?.findStep(step)
    }

    /// Done or Esc in the bar. With `selectMatch`, the current match is
    /// selected in the page.
    func close(selectMatch: Bool) {
        guard isOpen else { return }
        isOpen = false
        bridge?.closeFind(select: selectMatch)
        index = -1
        count = 0
    }

    // MARK: From the page

    func pageOpened(withSelection text: String) {
        if !text.isEmpty { query = text }
        search()
    }

    func pageReported(index: Int, count: Int) {
        self.index = index
        self.count = count
    }

    /// The page ended finding itself (Esc in the page, or another document).
    func pageClosed() {
        isOpen = false
        index = -1
        count = 0
    }
}
