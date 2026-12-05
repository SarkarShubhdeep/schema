// Find in page (#160). The bar is the app's (#191), floating over the page;
// this part finds and highlights. The app sends the query as it is typed
// (find), steps through matches (findStep) and closes it (closeFind); after
// each the page reports the current match and the count back. Case is
// ignored. Esc in the page also closes it.

import { Extension } from '@tiptap/core'
import { Plugin, PluginKey, TextSelection } from '@tiptap/pm/state'
import { Decoration, DecorationSet } from '@tiptap/pm/view'

const key = new PluginKey('schemaFind')
const empty = { query: '', matches: [], index: -1 }
let open = false

const post = (message) => {
  try {
    window.webkit?.messageHandlers?.schema?.postMessage(message)
  } catch (_) {
    // Running outside the app.
  }
}

// Every place `query` occurs, within one text block at a time.
export function findMatches(doc, query) {
  const needle = query.toLowerCase()
  const matches = []
  if (!needle) return matches
  doc.descendants((node, pos) => {
    if (!node.isTextblock) return true
    let text = ''
    const at = []
    node.forEach((child, offset) => {
      const start = pos + 1 + offset
      if (child.isText) {
        text += child.text
        for (let i = 0; i < child.text.length; i++) at.push(start + i)
      } else {
        // A mention or other inline node: one place no word runs through.
        text += '￼'
        at.push(start)
      }
    })
    const haystack = text.toLowerCase()
    for (let i = haystack.indexOf(needle); i >= 0; i = haystack.indexOf(needle, i + needle.length)) {
      matches.push({ from: at[i], to: at[i + needle.length - 1] + 1 })
    }
    return false
  })
  return matches
}

export const Find = Extension.create({
  name: 'schemaFind',

  addProseMirrorPlugins() {
    return [new Plugin({
      key,
      state: {
        init: () => empty,
        apply(tr, find) {
          const meta = tr.getMeta(key)
          if (meta) {
            const query = meta.query ?? find.query
            const matches = meta.query !== undefined ? findMatches(tr.doc, query) : find.matches
            const index = matches.length ? ((meta.index ?? 0) % matches.length + matches.length) % matches.length : -1
            return { query, matches, index }
          }
          if (!tr.docChanged || !find.query) return find
          const matches = findMatches(tr.doc, find.query)
          return { ...find, matches, index: matches.length ? Math.min(Math.max(find.index, 0), matches.length - 1) : -1 }
        },
      },
      props: {
        decorations(state) {
          const { matches, index } = key.getState(state)
          if (!matches.length) return null
          return DecorationSet.create(state.doc, matches.map((m, i) =>
            Decoration.inline(m.from, m.to, { class: i === index ? 'schema-find-match is-current' : 'schema-find-match' })))
        },
      },
    })]
  },
})

export const isFindOpen = () => open

// Tells the app where we are ("2 of 5"), and brings the current match into view.
const report = (editor) => {
  const { matches, index } = key.getState(editor.state)
  post({ type: 'find', index, count: matches.length })
  requestAnimationFrame(() => {
    const current = document.querySelector('.schema-find-match.is-current')
    if (!current) return
    const r = current.getBoundingClientRect()
    if (r.top < 8 || r.bottom > window.innerHeight - 8) current.scrollIntoView({ block: 'center' })
  })
}

const search = (editor, meta) => {
  editor.view.dispatch(editor.state.tr.setMeta(key, meta).setMeta('addToHistory', false))
  report(editor)
}

// The count follows edits made while finding.
export function refreshFind(editor) {
  if (open) report(editor)
}

// ⌘F: tells the app the selected words, to start from, as find does in
// most editors ("" when there are none).
export function openFind(editor) {
  open = true
  const { from, to, empty: isEmpty } = editor.state.selection
  const selected = isEmpty ? '' : editor.state.doc.textBetween(from, to, ' ')
  post({ type: 'findOpen', text: selected && !selected.includes('\n') && selected.length <= 100 ? selected : '' })
}

// Highlights `query`, starting from the first match at or after the caret.
export function setFindQuery(editor, query) {
  open = true
  const matches = findMatches(editor.state.doc, query)
  const at = editor.state.selection.from
  search(editor, { query, index: Math.max(0, matches.findIndex((m) => m.to > at)) })
}

// Next (+1) or previous (-1) match.
export function findStep(editor, step) {
  if (!open) return false
  const { index } = key.getState(editor.state)
  search(editor, { index: index + step })
  return true
}

// Ends finding. With `select`, the current match is selected in the page.
export function closeFind(editor, select = false) {
  if (!open) return
  open = false
  const { matches, index } = key.getState(editor.state)
  const match = matches[index]
  const tr = editor.state.tr.setMeta(key, { query: '', index: 0 }).setMeta('addToHistory', false)
  if (select && match) tr.setSelection(TextSelection.create(tr.doc, match.from, match.to))
  editor.view.dispatch(tr)
  post({ type: 'findClosed' })
}
