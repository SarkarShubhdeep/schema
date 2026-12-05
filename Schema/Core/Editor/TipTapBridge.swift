//
//  TipTapBridge.swift
//  Schema
//
//  The Swift half of the editor bridge (#76), kept apart from WKWebView so
//  it can be tested with a fake. It holds the document until the editor
//  says it is ready, never sends the same document twice, and does not echo
//  the editor's own changes back to it. Each document has a key (the page
//  or task it belongs to); a change comes back with the key it was made
//  in, so one still pending when the page switches is saved to its page.
//

import Foundation

/// Runs a script in the editor page. WKWebView in the app, a fake in tests.
@MainActor
protocol EditorScriptRunner: AnyObject {
    func run(_ script: String, arguments: [String: Any])
}

/// Clipboard commands the editor's right-click menu asks the app to run.
enum EditorEditCommand: String, Sendable {
    case cut
    case copy
    case paste
}

/// How the editor behaves: a page, or Quick note's note (#82).
enum EditorMode: String, Sendable {
    case page
    case note
}

/// Where the caret goes when Swift moves focus into the editor. `keep`
/// leaves the selection as it is (after Find in page, its match).
enum EditorFocusPosition: String, Sendable {
    case start
    case end
    case keep
}

/// Asks the editor to take focus. A new token asks again, even for the same position.
struct EditorFocusRequest: Equatable, Sendable {
    var position: EditorFocusPosition
    var token = UUID()
}

/// Where you were in a document (#164): how far it was scrolled, the
/// selection, and whether you were typing in it.
struct EditorPosition: Equatable, Sendable {
    var scrollY: Double
    var anchor: Int
    var head: Int
    var isFocused: Bool

    init(scrollY: Double, anchor: Int, head: Int, isFocused: Bool) {
        self.scrollY = scrollY
        self.anchor = anchor
        self.head = head
        self.isFocused = isFocused
    }

    init?(_ body: [String: Any]) {
        guard let scrollY = (body["scrollY"] as? NSNumber)?.doubleValue,
              let anchor = (body["anchor"] as? NSNumber)?.intValue,
              let head = (body["head"] as? NSNumber)?.intValue else { return nil }
        self.init(scrollY: scrollY, anchor: anchor, head: head, isFocused: (body["focused"] as? Bool) ?? false)
    }

    var dictionary: [String: Any] {
        ["scrollY": scrollY, "anchor": anchor, "head": head, "focused": isFocused]
    }
}

/// The last position in each page's and task's document, for this run of
/// the app (#164). Editors come and go with their pages, so it lives here.
@MainActor
final class EditorPositionStore {
    static let shared = EditorPositionStore()
    private var positions: [String: EditorPosition] = [:]

    subscript(key: String) -> EditorPosition? {
        get { positions[key] }
        set { positions[key] = newValue }
    }
}

/// Go to line from a tag page (#102): put the caret on the block at `path`
/// in the document `key` and scroll to it. A new token asks again.
struct EditorRevealRequest: Equatable, Sendable {
    var key: String
    var path: [Int]
    var token = UUID()
}

@MainActor
final class TipTapBridge {
    weak var runner: (any EditorScriptRunner)?

    /// The document changed: its JSON text and its key.
    var onChange: ((_ json: String, _ key: String) -> Void)?
    var onEscape: (() -> Void)?
    /// ↑ on the first line, or Backspace at its start: back to the title
    /// (#159). Carries the line's text when Backspace joined it onto the
    /// title (#189), otherwise "".
    var onToTitle: ((_ appended: String) -> Void)?
    var onFocusChange: ((Bool) -> Void)?
    var onError: ((String) -> Void)?
    /// How long the editor took to show a document, in milliseconds.
    var onLoaded: ((Double) -> Void)?
    /// Copy as Markdown from a block's menu (#79): the block as a TipTap document.
    var onCopyMarkdown: ((_ json: String) -> Void)?
    /// Make task in … on a to-do (#80): the line's text and the page. Returns
    /// the new task's id, which the line is then linked to; nil if none was made.
    var onMakeTask: ((_ text: String, _ pageID: UUID) -> UUID?)?
    /// "Task in …" on a linked to-do.
    var onOpenTask: ((UUID) -> Void)?
    /// Move task to … on a linked to-do: the task and the page.
    var onMoveTask: ((_ taskID: UUID, _ pageID: UUID) -> Void)?
    /// Cut, Copy or Paste from the editor's right-click menu (#83).
    var onEditCommand: ((EditorEditCommand) -> Void)?
    /// Quick note (#82): Return saves the note (its JSON text); asTask for ⌘Return.
    var onSubmit: ((_ json: String, _ asTask: Bool) -> Void)?
    /// A mention chip was clicked (#81).
    var onOpenMention: ((EditorMention) -> Void)?
    /// ⌘-click on a link (#187): web, mail and phone links only.
    var onOpenLink: ((URL) -> Void)?
    /// Find in page for this editor (#191): the floating bar's state.
    weak var find: EditorFind? {
        didSet { find?.bridge = self }
    }
    /// "Change the default page…" in Make task in.
    var onChangeDefaultPage: (() -> Void)?
    /// "Open in …" on a synced block (#113): the page or task it lives in,
    /// and the block's lasting id.
    var onOpenTagged: ((_ holderID: UUID, _ blockID: String?, _ isTask: Bool) -> Void)?
    /// Synced blocks taken off a tag page by hand (#113): the tag comes off
    /// each where it lives.
    var onSyncedRemoved: (([(holderID: UUID, blockID: String, kind: String)]) -> Void)?
    /// "Delete everywhere…" on a synced block (#113).
    var onDeleteSynced: ((_ holderID: UUID, _ blockID: String, _ kind: String, _ source: String) -> Void)?

    /// Where each document was left, so it opens there again (#164).
    var positions = EditorPositionStore.shared

    private(set) var isReady = false
    /// The document the editor shows now, as far as Swift knows.
    private(set) var shownJSON: String?
    private(set) var shownKey: String?
    private var wantedJSON: String?
    private var wantedKey: String?
    private var pendingFocus: EditorFocusRequest?
    /// Context sent with a `schemaEditor` method (setTaskContext,
    /// setMentionContext): what Swift wants shown and what was last sent.
    private var wantedContexts: [String: String] = [:]
    private var shownContexts: [String: String] = [:]
    private var lastFocus: EditorFocusRequest?
    private var pendingReveal: EditorRevealRequest?
    private var lastReveal: EditorRevealRequest?

    /// Show this document (TipTap JSON text) for `key`. Sent once the editor is ready.
    func show(_ json: String, key: String) {
        wantedJSON = json
        wantedKey = key
        flush()
    }

    /// The to-do pages a line can become a task in and the tasks lines are
    /// linked to, as JSON text (see `EditorTaskContext`). Sent when it changes.
    func setTaskContext(_ json: String) {
        wantedContexts["setTaskContext"] = json
        flush()
    }

    /// The pages and open tasks @ can mention (#81), as JSON text (see
    /// `EditorMentionContext`). Sent when it changes.
    func setMentionContext(_ json: String) {
        wantedContexts["setMentionContext"] = json
        flush()
    }

    /// Replacements as you type, like -> to → (#99), from Settings.
    func setTypography(_ isOn: Bool) {
        wantedContexts["setTypography"] = isOn ? "true" : "false"
        flush()
    }

    /// Your snippets (#101), as the JSON Settings stores. Sent when they change.
    func setSnippets(_ json: String) {
        wantedContexts["setSnippets"] = json
        flush()
    }

    /// A tag page's synced blocks (#113), as JSON text; "null" on every
    /// other page. Sent when they change.
    func setSyncedBlocks(_ json: String) {
        wantedContexts["setSyncedBlocks"] = json
        flush()
    }

    func reveal(_ request: EditorRevealRequest?) {
        guard let request, request != lastReveal else { return }
        pendingReveal = request
        flush()
    }

    /// A page, or Quick note's small note where Return saves (#82).
    func setMode(_ mode: EditorMode) {
        wantedContexts["setMode"] = "\"\(mode.rawValue)\""
        flush()
    }

    func focus(_ request: EditorFocusRequest?) {
        guard let request, request != lastFocus else { return }
        pendingFocus = request
        flush()
    }

    /// A message from the page: `{ type, ... }`.
    func receive(_ body: [String: Any]) {
        guard let type = body["type"] as? String else { return }
        switch type {
        case "ready":
            isReady = true
            flush()
        case "change":
            guard let json = Self.jsonText(body["json"]), let key = body["key"] as? String else { return }
            if key == shownKey {
                shownJSON = json
                if key == wantedKey { wantedJSON = json }
            }
            onChange?(json, key)
        case "loaded":
            onLoaded?((body["ms"] as? Double) ?? 0)
        case "escape":
            onEscape?()
        case "toTitle":
            onToTitle?((body["append"] as? String) ?? "")
        case "focus":
            onFocusChange?((body["focused"] as? Bool) ?? false)
        case "position":
            guard let key = body["key"] as? String, let position = EditorPosition(body) else { return }
            positions[key] = position
        case "copyMarkdown":
            guard let json = Self.jsonText(body["json"]) else { return }
            onCopyMarkdown?(json)
        case "makeTask":
            guard let ref = body["ref"] as? String,
                  let text = body["text"] as? String,
                  let pageID = (body["pageId"] as? String).flatMap(UUID.init(uuidString:)) else { return }
            let taskID = onMakeTask?(text, pageID)
            guard isReady, let runner else { return }
            runner.run("window.schemaEditor.linkTask(ref, taskId)", arguments: ["ref": ref, "taskId": taskID?.uuidString ?? NSNull()])
        case "openTask":
            guard let id = (body["taskId"] as? String).flatMap(UUID.init(uuidString:)) else { return }
            onOpenTask?(id)
        case "moveTask":
            guard let taskID = (body["taskId"] as? String).flatMap(UUID.init(uuidString:)),
                  let pageID = (body["pageId"] as? String).flatMap(UUID.init(uuidString:)) else { return }
            onMoveTask?(taskID, pageID)
        case "editCommand":
            guard let command = (body["command"] as? String).flatMap(EditorEditCommand.init(rawValue:)) else { return }
            onEditCommand?(command)
        case "submit":
            guard let json = Self.jsonText(body["json"]) else { return }
            onSubmit?(json, (body["asTask"] as? Bool) ?? false)
        case "openMention":
            guard let mention = EditorMention(kind: body["kind"] as? String, id: body["id"] as? String) else { return }
            onOpenMention?(mention)
        case "findOpen":
            find?.pageOpened(withSelection: (body["text"] as? String) ?? "")
        case "find":
            find?.pageReported(index: (body["index"] as? Int) ?? -1, count: (body["count"] as? Int) ?? 0)
        case "findClosed":
            find?.pageClosed()
        case "openLink":
            guard let url = Self.openableLink(body["href"] as? String) else { return }
            onOpenLink?(url)
        case "changeDefaultPage":
            onChangeDefaultPage?()
        case "openTagged":
            guard let id = (body["holderId"] as? String).flatMap(UUID.init(uuidString:)) else { return }
            onOpenTagged?(id, body["bid"] as? String, (body["isTask"] as? Bool) ?? false)
        case "syncedRemoved":
            let items = (body["items"] as? [[String: Any]] ?? []).compactMap { item -> (holderID: UUID, blockID: String, kind: String)? in
                guard let id = (item["holderId"] as? String).flatMap(UUID.init(uuidString:)),
                      let bid = item["bid"] as? String,
                      item["after"] == nil || item["after"] is NSNull else { return nil }
                return (id, bid, item["kind"] as? String ?? "paragraph")
            }
            if !items.isEmpty { onSyncedRemoved?(items) }
        case "deleteSynced":
            guard let id = (body["holderId"] as? String).flatMap(UUID.init(uuidString:)),
                  let bid = body["bid"] as? String else { return }
            onDeleteSynced?(id, bid, body["kind"] as? String ?? "paragraph", body["source"] as? String ?? "")
        case "error":
            onError?("\(body["message"] ?? "") \(body["source"] ?? "")")
        default:
            break
        }
    }

    /// A link's address if it is one to open from a page: web, mail or
    /// phone. Anything else (file:, javascript:, app schemes) stays shut.
    static func openableLink(_ href: String?) -> URL? {
        guard let href, let url = URL(string: href.trimmingCharacters(in: .whitespaces)),
              let scheme = url.scheme?.lowercased(),
              ["http", "https", "mailto", "tel"].contains(scheme) else { return nil }
        return url
    }

    // MARK: Find in page (#191)

    func openFind() { runFind("window.schemaEditor.openFind()") }
    func find(_ query: String) { runFind("window.schemaEditor.find(query)", ["query": query]) }
    func findStep(_ step: Int) { runFind("window.schemaEditor.findStep(step)", ["step": step]) }
    func closeFind(select: Bool) { runFind("window.schemaEditor.closeFind(select)", ["select": select]) }

    private func runFind(_ script: String, _ arguments: [String: Any] = [:]) {
        guard isReady, let runner else { return }
        runner.run(script, arguments: arguments)
    }

    /// The page went away (its process ended): wait for a new "ready", then send the document again.
    func pageDidReset() {
        isReady = false
        shownJSON = nil
        shownKey = nil
        shownContexts = [:]
    }

    private func flush() {
        guard isReady, let runner else { return }
        var restoresFocus = false
        if let wantedJSON, let wantedKey, wantedJSON != shownJSON || wantedKey != shownKey {
            // Another document opens where it was left (#164).
            let position = wantedKey != shownKey ? positions[wantedKey] : nil
            shownJSON = wantedJSON
            shownKey = wantedKey
            runner.run(
                "window.schemaEditor.setContent(JSON.parse(json), key, position)",
                arguments: ["json": wantedJSON, "key": wantedKey, "position": position?.dictionary ?? NSNull()]
            )
            restoresFocus = position?.isFocused == true
        }
        for (method, json) in wantedContexts.sorted(by: { $0.key < $1.key }) where shownContexts[method] != json {
            shownContexts[method] = json
            runner.run("window.schemaEditor.\(method)(JSON.parse(json))", arguments: ["json": json])
        }
        if let pendingFocus {
            lastFocus = pendingFocus
            self.pendingFocus = nil
            runner.run("window.schemaEditor.focus(position)", arguments: ["position": pendingFocus.position.rawValue])
        } else if restoresFocus {
            // You were typing in it: the caret comes back where it was.
            runner.run("window.schemaEditor.focus(position)", arguments: ["position": "keep"])
        }
        // Only once its document is the one on screen.
        if let pendingReveal, pendingReveal.key == shownKey {
            lastReveal = pendingReveal
            self.pendingReveal = nil
            runner.run("window.schemaEditor.revealPath(path)", arguments: ["path": pendingReveal.path])
        }
    }

    /// A block path from the page: an array of indexes.
    static func path(_ object: Any?) -> [Int]? {
        guard let items = object as? [Any] else { return nil }
        let path = items.compactMap { ($0 as? NSNumber)?.intValue }
        return path.count == items.count ? path : nil
    }

    static func jsonText(_ object: Any?) -> String? {
        guard let object, JSONSerialization.isValidJSONObject(object),
              let data = try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys]) else { return nil }
        return String(data: data, encoding: .utf8)
    }
}

/// What the editor needs to offer Make task in … and show Task in … (#80).
struct EditorTaskContext: Encodable, Equatable {
    struct Page: Encodable, Equatable {
        var id: String
        var title: String
        var isDefault: Bool
    }

    struct Task: Encodable, Equatable {
        var page: String
        var pageId: String
    }

    var pages: [Page] = []
    var tasks: [String: Task] = [:]

    var json: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return (try? encoder.encode(self)).flatMap { String(data: $0, encoding: .utf8) } ?? #"{"pages":[],"tasks":{}}"#
    }
}

/// What @ can mention (#81): every page and the open tasks.
struct EditorMentionContext: Encodable, Equatable {
    struct Page: Encodable, Equatable {
        var id: String
        var title: String
        var kind: String
    }

    struct Task: Encodable, Equatable {
        var id: String
        var title: String
        var page: String
    }

    struct Tag: Encodable, Equatable {
        var id: String
        var title: String
    }

    var pages: [Page] = []
    var tasks: [Task] = []
    /// Tag pages (#102): the # menu offers them and their chips follow renames.
    var tags: [Tag] = []

    var json: String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return (try? encoder.encode(self)).flatMap { String(data: $0, encoding: .utf8) } ?? #"{"pages":[],"tasks":[]}"#
    }
}

/// A clicked mention chip (#81): what it points to.
enum EditorMention: Equatable {
    case page(UUID)
    case task(UUID)
    /// A #tag (#102): its tag page.
    case tag(UUID)
    /// A day (@today, @tomorrow) or a moment (@now), at local midnight or the exact time.
    case date(Date)

    init?(kind: String?, id: String?, calendar: Calendar = .current) {
        guard let id else { return nil }
        switch kind {
        case "page":
            guard let uuid = UUID(uuidString: id) else { return nil }
            self = .page(uuid)
        case "task":
            guard let uuid = UUID(uuidString: id) else { return nil }
            self = .task(uuid)
        case "tag":
            guard let uuid = UUID(uuidString: id) else { return nil }
            self = .tag(uuid)
        case "date":
            let parts = id.split(separator: "-").compactMap { Int($0) }
            guard parts.count == 3,
                  let day = calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2])) else { return nil }
            self = .date(day)
        case "time":
            let parser = ISO8601DateFormatter()
            parser.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            guard let date = parser.date(from: id) ?? ISO8601DateFormatter().date(from: id) else { return nil }
            self = .date(date)
        default:
            return nil
        }
    }
}
