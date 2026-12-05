// Pasting Markdown (#79): text copied from a Markdown file or another
// Markdown app pastes as headings, lists, to-dos, quotes, code and marks,
// not as the raw # and ** characters. Rich text from other apps (HTML with
// real headings, lists or bold) pastes as ProseMirror reads it. ⇧⌘V pastes
// plain text, and nothing is read as Markdown inside a code block.
//
// Several lines pasted into a to-do or list item (#158) become one item per
// line, of the same kind, next to it. At the end of an item with text they
// start below it; elsewhere the first line joins the item at the caret, and
// the text after the caret ends up after the last line. List
// markers at the start of a line ("- ", "1. ", "[ ] ") are dropped, "[x]"
// keeps the to-do ticked, and indented lines nest.

import { TextSelection } from '@tiptap/pm/state'

const BLOCK = /^(#{1,6} |[-*+] |\d{1,9}[.)] |> |```|~~~|[-*+] \[[ xX]\] |(---|\*\*\*|___)\s*$)/m
const INLINE = /\*\*[^*\n]+\*\*|~~[^~\n]+~~|`[^`\n]+`|\[[^\]\n]+\]\([^)\s]+\)|(^|[^\w*])\*[^*\s][^*\n]*\*(?![\w*])|(^|[^\w])_[^_\s][^_\n]*_(?!\w)/

export const looksLikeMarkdown = (text) => BLOCK.test(text) || INLINE.test(text)

// HTML that already says what is a heading, list or mark.
const RICH_HTML = /<(h[1-6]|ul|ol|li|strong|b|em|i|blockquote|pre|table|a\s)[\s>]/i

export function markdownPaste(editor) {
  return (view, event) => {
    const data = event.clipboardData
    if (!data || view.input?.shiftKey) return false
    if (editor.isActive('codeBlock')) return false
    const text = data.getData('text/plain')
    if (!text || !looksLikeMarkdown(text)) return false
    const html = data.getData('text/html')
    if (html && RICH_HTML.test(html)) return false
    const doc = editor.markdown?.parse(text)
    if (!doc?.content?.length) return false
    // One line of text joins the line it is pasted into.
    const single = doc.content.length === 1 && doc.content[0].type === 'paragraph'
    const content = single ? (doc.content[0].content || []) : doc.content
    editor.chain().focus().insertContent(content).scrollIntoView().run()
    return true
  }
}

// A line that is a block of its own kind (heading, code, quote, divider):
// such pastes are left to the Markdown paste.
const OTHER_BLOCK = /^\s*(#{1,6} |```|~~~|> |(---|\*\*\*|___)\s*$)/
const MARKER = /^(?:[-*+•]\s+)?(?:\d{1,9}[.)]\s+)?(?:\[([ xX]?)\]\s+)?/

// One pasted line: how deep it is, its text without a list marker, and
// whether it was a ticked to-do.
export function readLine(line) {
  const indent = line.match(/^[ \t]*/)[0].replace(/\t/g, '  ').length
  const rest = line.trimStart()
  const marker = rest.match(MARKER)
  return {
    depth: Math.floor(indent / 2),
    text: rest.slice(marker[0].length).trimEnd(),
    checked: /[xX]/.test(marker[1] || ''),
  }
}

export function linesPaste(editor) {
  return (view, event) => {
    const data = event.clipboardData
    if (!data) return false
    const { state } = view
    const { $from, $to } = state.selection
    if ($from.parent !== $to.parent) return false
    const item = ['taskItem', 'listItem'].find((name) => editor.isActive(name))
    if (!item || editor.isActive('codeBlock')) return false
    // Blocks copied from a page keep exactly what they were.
    if (data.getData('text/html').includes('data-pm-slice')) return false
    const text = data.getData('text/plain')
    const lines = (text || '').split(/\r?\n/).filter((line) => line.trim())
    if (lines.length < 2 || lines.some((line) => OTHER_BLOCK.test(line))) return false

    const plain = view.input?.shiftKey
    const inline = (value) => {
      if (plain || !value) return value
      const doc = editor.markdown?.parse(value)
      const first = doc?.content?.[0]
      return first?.type === 'paragraph' && doc.content.length === 1 ? (first.content || value) : value
    }
    const read = lines.map(readLine)
    const base = read[0].depth
    let depth = base
    // Step by step, not one chain: lifting an item in a chain trips over
    // positions (TipTap). `editor.commands` is read for every step, since
    // it holds the state it was read in. The steps are then put back and
    // applied as one change, so one ⌘Z takes the whole paste back.
    const before = editor.state
    const run = new Proxy({}, { get: (_, name) => editor.commands[name] })
    run.focus()
    run.deleteSelection()
    // At the end of an item that has text, the pasted lines start below it.
    const { $from: at } = editor.state.selection
    const startsBelow = at.parent.content.size > 0 && at.parentOffset === at.parent.content.size
    read.forEach((line, index) => {
      if (index > 0 || startsBelow) {
        run.splitListItem(item)
        for (; depth < line.depth; depth++) run.sinkListItem(item)
        for (; depth > Math.max(base, line.depth); depth--) run.liftListItem(item)
        if (item === 'taskItem') run.updateAttributes('taskItem', { checked: line.checked })
      }
      if (line.text) run.insertContent(inline(line.text))
    })
    const after = editor.state
    view.updateState(before)
    const tr = before.tr.replaceWith(0, before.doc.content.size, after.doc.content)
    tr.setSelection(TextSelection.create(tr.doc, after.selection.anchor, after.selection.head))
    view.dispatch(tr.scrollIntoView())
    return true
  }
}
