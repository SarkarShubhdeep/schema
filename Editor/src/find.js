// Find in page (#160). ⌘F (sent by the app) opens a small bar at the top
// right of the page; matches are highlighted as you type, ignoring case.
// Return and ⌘G go to the next match, ⇧Return and ⇧⌘G to the previous one,
// Esc closes the bar and leaves the current match selected.

import { Extension } from '@tiptap/core'
import { Plugin, PluginKey, TextSelection } from '@tiptap/pm/state'
import { Decoration, DecorationSet } from '@tiptap/pm/view'

const key = new PluginKey('schemaFind')
const empty = { query: '', matches: [], index: -1 }
let bar = null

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

export const isFindOpen = () => bar !== null

const show = (editor) => {
  bar.count.textContent = countText(editor)
  requestAnimationFrame(() => {
    const current = document.querySelector('.schema-find-match.is-current')
    if (!current) return
    const r = current.getBoundingClientRect()
    const top = bar.el.getBoundingClientRect().bottom + 8
    if (r.top < top || r.bottom > window.innerHeight - 8) current.scrollIntoView({ block: 'center' })
  })
}

const search = (editor, meta) => {
  editor.view.dispatch(editor.state.tr.setMeta(key, meta).setMeta('addToHistory', false))
  show(editor)
}

// The count follows edits made while the bar is open.
export function refreshFind(editor) {
  if (bar) bar.count.textContent = countText(editor)
}

const countText = (editor) => {
  const { matches, index } = key.getState(editor.state)
  return !bar.input.value ? '' : matches.length ? `${index + 1} of ${matches.length}` : 'No results'
}

// Next (+1) or previous (-1) match.
export function findStep(editor, step) {
  if (!bar) return false
  const { index } = key.getState(editor.state)
  search(editor, { index: index + step })
  return true
}

export function openFind(editor) {
  if (bar) {
    bar.input.focus()
    bar.input.select()
    return
  }
  const el = document.createElement('div')
  el.className = 'schema-menu schema-find'
  el.setAttribute('role', 'search')
  const input = document.createElement('input')
  input.type = 'text'
  input.placeholder = 'Find in page'
  input.spellcheck = false
  input.autocomplete = 'off'
  input.setAttribute('aria-label', 'Find in page')
  const count = document.createElement('span')
  count.className = 'schema-find-count'
  count.setAttribute('aria-live', 'polite')
  el.append(input, count)
  document.body.appendChild(el)
  // Room above the first line, so the bar never covers a match there.
  document.body.classList.add('has-find')
  bar = { el, input, count }

  // Start from the selected word, as find does in most editors.
  const { from, to, empty: isEmpty } = editor.state.selection
  const selected = isEmpty ? '' : editor.state.doc.textBetween(from, to, ' ')
  if (selected && !selected.includes('\n') && selected.length <= 100) input.value = selected

  input.addEventListener('input', () => {
    // The first match at or after the caret.
    const matches = findMatches(editor.state.doc, input.value)
    const at = editor.state.selection.from
    const index = Math.max(0, matches.findIndex((m) => m.to > at))
    search(editor, { query: input.value, index })
  })
  input.addEventListener('keydown', (event) => {
    if (event.isComposing) return
    const mod = /Mac/.test(navigator.platform) ? event.metaKey : event.ctrlKey
    if (event.key === 'Enter' && !mod) findStep(editor, event.shiftKey ? -1 : 1)
    else if (mod && !event.altKey && event.key.toLowerCase() === 'g') findStep(editor, event.shiftKey ? -1 : 1)
    else if (event.key === 'Escape') closeFind(editor, true)
    else return
    event.preventDefault()
    event.stopPropagation()
  })
  input.dispatchEvent(new Event('input'))
  input.focus()
  input.select()
}

// Closes the bar. With `select`, the caret goes back to the page with the
// current match selected.
export function closeFind(editor, select = false) {
  if (!bar) return
  const { matches, index } = key.getState(editor.state)
  const match = matches[index]
  bar.el.remove()
  bar = null
  document.body.classList.remove('has-find')
  const tr = editor.state.tr.setMeta(key, { query: '', index: 0 }).setMeta('addToHistory', false)
  if (select && match) tr.setSelection(TextSelection.create(tr.doc, match.from, match.to))
  editor.view.dispatch(tr)
  if (select) editor.commands.focus()
}
