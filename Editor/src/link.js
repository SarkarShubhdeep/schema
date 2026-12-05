// A link from the keyboard (#161). ⌘K with text selected, or with the caret
// in a link, opens a small field under it: Return applies, an empty field
// removes the link, Esc or clicking away leaves things as they were. With
// nothing selected and no link, ⌘K stays the app's Search.

import { Extension, getMarkRange } from '@tiptap/core'
import { Plugin, PluginKey, TextSelection } from '@tiptap/pm/state'
import { Decoration, DecorationSet } from '@tiptap/pm/view'

const key = new PluginKey('schemaLinkField')
let field = null

// Keeps the text being linked highlighted while the field has the focus.
export const LinkField = Extension.create({
  name: 'schemaLinkField',

  addProseMirrorPlugins() {
    return [new Plugin({
      key,
      state: {
        init: () => null,
        apply(tr, range) {
          const meta = tr.getMeta(key)
          if (meta !== undefined) return meta
          return range && { from: tr.mapping.map(range.from), to: tr.mapping.map(range.to) }
        },
      },
      props: {
        decorations(state) {
          const range = key.getState(state)
          if (!range || range.from >= range.to) return null
          return DecorationSet.create(state.doc, [Decoration.inline(range.from, range.to, { class: 'schema-link-target' })])
        },
      },
    })]
  },
})

// What was typed, as a link: a scheme is kept, an address gets mailto:,
// anything else is a web address.
export function linkFrom(text) {
  const t = text.trim()
  if (!t) return ''
  if (/^[a-z][a-z0-9+.-]*:\/\//i.test(t) || /^(mailto|tel):/i.test(t)) return t
  if (/^[^\s@/]+@[^\s@/]+\.[^\s@/]+$/.test(t)) return `mailto:${t}`
  return `https://${t}`
}

export const isLinkFieldOpen = () => field !== null

export function closeLinkField() {
  field?.finish(false, false)
}

// Opens the field for the selection, or for the link around the caret.
// Returns false when there is nothing to link, so ⌘K can go to the app.
export function openLinkField(editor) {
  const { state, view } = editor
  const { selection } = state
  const linkType = state.schema.marks.link
  if (!linkType || !(selection instanceof TextSelection)) return false
  if (selection.$from.parent.type.spec.code) return false
  let { from, to } = selection
  if (selection.empty) {
    const range = getMarkRange(selection.$from, linkType)
    if (!range) return false
    ;({ from, to } = range)
  }
  const current = editor.getAttributes('link').href || ''

  closeLinkField()
  view.dispatch(state.tr.setMeta(key, { from, to }).setMeta('addToHistory', false))

  const el = document.createElement('div')
  el.className = 'schema-menu schema-link-field'
  const input = document.createElement('input')
  input.type = 'text'
  input.placeholder = 'Paste or type a link'
  input.value = current
  input.spellcheck = false
  input.autocomplete = 'off'
  input.setAttribute('aria-label', 'Link')
  el.appendChild(input)
  document.body.appendChild(el)

  // Under the text, or above it when there is no room below.
  const start = view.coordsAtPos(from)
  const end = view.coordsAtPos(to)
  const margin = 8
  const width = el.offsetWidth
  const height = el.offsetHeight
  const left = Math.min(Math.max(margin, start.left - 8), window.innerWidth - width - margin)
  let top = end.bottom + 6
  if (top + height > window.innerHeight - margin) top = Math.max(margin, start.top - height - 6)
  el.style.left = `${left + window.scrollX}px`
  el.style.top = `${top + window.scrollY}px`

  const finish = (apply, refocus) => {
    if (field?.el !== el) return
    field = null
    el.remove()
    const range = key.getState(editor.state)
    editor.view.dispatch(editor.state.tr.setMeta(key, null).setMeta('addToHistory', false))
    if (!range || !refocus) return
    const chain = editor.chain().focus().setTextSelection(range)
    if (apply) {
      const href = linkFrom(input.value)
      if (href) chain.setLink({ href })
      else chain.unsetLink()
      chain.setTextSelection(range.to)
    }
    chain.run()
  }
  field = { el, finish }

  input.addEventListener('keydown', (event) => {
    if (event.isComposing) return
    if (event.key === 'Enter') finish(true, true)
    else if (event.key === 'Escape') finish(false, true)
    else return
    event.preventDefault()
    event.stopPropagation()
  })
  // Clicking elsewhere closes it and leaves the caret where you clicked.
  input.addEventListener('blur', () => finish(false, false))
  input.focus()
  input.select()
  return true
}
