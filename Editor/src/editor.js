// Schema's page editor: TipTap (ProseMirror) inside a WKWebView (#76).
//
// Bridge
//   Swift → JS: window.schemaEditor.setContent(json, key, position), .focus(where), .getJSON(),
//     position: where this document was left ({ scrollY, anchor, head }), or null (#164),
//     .focus("keep") keeps the selection,
//     .openFind(), .find(query), .findStep(±1), .closeFind(select): Find in page,
//     driven by the app's floating bar (#160, #191); see find.js,
//     .setTaskContext({ pages, tasks }), .linkTask(ref, taskId) (see tasks.js),
//     .setMentionContext({ pages, tasks }) (see mention.js),
//     .setTypography(on): replacements as you type, from Settings (see typography.js),
//     .setSnippets([{ trigger, text }]): your own snippets, from Settings (see snippets.js),
//     .setSyncedBlocks({ grouped, hideDone, tagLabel, blocks }): a tag page's synced blocks (see synced.js),
//     .revealPath([i, j, …]): caret to a block and scroll to it, for Go to line (#102),
//     .setMode("page" | "note"): Quick note (#82) is a small note, not a page:
//     Return saves, ⇧Return starts a new line, ⌘Return saves as a task, and
//     there is no block handle.
//     key names the page or task the document belongs to. A new key gets a
//     fresh undo history, and every change carries the key it was made in,
//     so a change still pending when the page switches is saved to its page.
//   JS → Swift: webkit.messageHandlers.schema.postMessage({ type, ... })
//     ready   – the editor is mounted and can take content
//     change  – the document changed (debounced); carries key, json and plain text
//     loaded  – a document from setContent is on screen; carries ms
//     escape  – Esc pressed with nothing to close, so the app can take focus
//     toTitle – ↑ on the first line, or Backspace at its start (#159): the app
//               moves the caret to the end of the title. Backspace on a line
//               with text removes it and carries it as append (#189); the
//               app adds it to the title, caret where they meet
//     focus   – the editor gained or lost focus
//     position – where you are in the document (debounced): key, scrollY,
//                anchor, head and focused, so the app can bring you back (#164)
//     copyMarkdown – Copy as Markdown on a block; carries the block as a document
//     makeTask – make a task from a to-do (#80); carries ref, text and pageId.
//                The app answers with linkTask(ref, taskId), or null if it could not.
//     openTask – open the task a to-do was made into; carries taskId
//     changeDefaultPage – "Change the default page…" from Make task in
//     openMention – a mention chip was clicked (#81); carries kind and id
//     editCommand – Cut, Copy or Paste from the right-click menu (#83); carries
//                command, which the app runs on the web view as ⌘X, ⌘C or ⌘V would
//     findOpen / find / findClosed – Find in page (#191): the selected words to
//               start from; the current match and count; finding ended
//     openLink – ⌘-click on a link (#187); carries href, which the app opens
//     submit   – Quick note (mode "note", #82): Return saves; carries asTask (⌘Return) and json
//     error   – a script error, for the app's log

import { Editor } from '@tiptap/core'
import StarterKit from '@tiptap/starter-kit'
import { TaskList, TaskItem } from '@tiptap/extension-list'
import { Placeholder } from '@tiptap/extensions'
import { Markdown } from '@tiptap/markdown'
import { EditorState, TextSelection } from '@tiptap/pm/state'
import { installHandle } from './handle.js'
import { updateSlash, openTurnInto } from './slash.js'
import { menuKeyDown, isMenuOpen, closeMenu } from './menu.js'
import { blockAt, duplicate, moveBlock } from './blocks.js'
import { markdownPaste, linesPaste } from './paste.js'
import { installTasks, setTaskContext, linkTask, toggleToDos } from './tasks.js'
import { Mention, TagChips, setMentionContext, updateMention } from './mention.js'
import { revealPath } from './tagged.js'
import { BlockIDs, SyncedBlock, setSyncedBlocks } from './synced.js'
import { RevealMarkdown, restoreRevealed } from './reveal.js'
import { SchemaTypography, setTypography } from './typography.js'
import { Snippets, setSnippets } from './snippets.js'
import { TabStaysInEditor, TopLevelItemsStay } from './tabkeys.js'
import { LinkField, openLinkField, closeLinkField } from './link.js'
import { Find, openFind, closeFind, isFindOpen, findStep, refreshFind, setFindQuery } from './find.js'

const post = (message) => {
  try {
    window.webkit?.messageHandlers?.schema?.postMessage(message)
  } catch (_) {
    // Running outside the app (a browser while developing): nothing to tell.
  }
}

// Script errors go to the app's log, since the web view has no console of its own.
window.addEventListener('error', (event) => post({ type: 'error', message: String(event.message), source: `${event.filename}:${event.lineno}` }))
window.addEventListener('unhandledrejection', (event) => post({ type: 'error', message: String(event.reason) }))

// A to-do made into a task keeps the task's id (#40, #77), so ticking one
// can tick the other. Without this attribute TipTap would drop the id.
const SchemaTaskItem = TaskItem.extend({
  addAttributes() {
    return {
      ...this.parent?.(),
      taskId: {
        default: null,
        keepOnSplit: false,
        parseHTML: (element) => element.getAttribute('data-task-id'),
        renderHTML: (attributes) => (attributes.taskId ? { 'data-task-id': attributes.taskId } : {}),
      },
    }
  },
  // The checkbox is left out of the Tab order (#155). Set before the item is
  // on the page: changing it later is a DOM change TipTap redraws, forever.
  addNodeView() {
    const render = this.parent?.()
    if (!render) return null
    return (props) => {
      const view = render(props)
      const box = view.dom.querySelector?.('input[type="checkbox"]')
      if (box) box.tabIndex = -1
      return view
    }
  },
})

let currentKey = null
let changeTimer = null
const postChange = (e) => {
  clearTimeout(changeTimer)
  changeTimer = null
  post({ type: 'change', key: currentKey, json: e.getJSON(), text: e.getText({ blockSeparator: '\n' }) })
}
const sendChange = (e) => {
  clearTimeout(changeTimer)
  changeTimer = setTimeout(() => postChange(e), 250)
}
// Sends a change that is still waiting, before the document is replaced or
// the app takes focus.
const flushChange = (e) => {
  if (changeTimer !== null) postChange(e)
}

// Where you are, for coming back to this document later (#164).
let positionTimer = null
const postPosition = () => {
  clearTimeout(positionTimer)
  positionTimer = null
  if (currentKey === null) return
  const { anchor, head } = editor.state.selection
  post({ type: 'position', key: currentKey, scrollY: window.scrollY, anchor, head, focused: editor.view.hasFocus() })
}
const sendPosition = () => {
  clearTimeout(positionTimer)
  positionTimer = setTimeout(postPosition, 300)
}
const flushPosition = () => {
  if (positionTimer !== null) postPosition()
}
window.addEventListener('scroll', sendPosition, { passive: true })

// Puts the selection and scroll back where `position` says, if it still fits.
const restorePosition = (position) => {
  if (!position) return
  const size = editor.state.doc.content.size
  const fits = (n) => Number.isInteger(n) && n >= 0 && n <= size
  if (fits(position.anchor) && fits(position.head)) {
    try {
      const selection = TextSelection.create(editor.state.doc, position.anchor, position.head)
      editor.view.dispatch(editor.state.tr.setSelection(selection).setMeta('addToHistory', false))
    } catch (_) {
      // The document changed under the old position: start at the top.
    }
  }
  requestAnimationFrame(() => window.scrollTo(0, position.scrollY || 0))
}

const isMac = /Mac/.test(navigator.platform)
let mode = 'page'

// ⇧Return in a note: what Return does on a page (a new list item or block).
const newLine = (e) => e.commands.first(({ commands }) => [
  () => commands.splitListItem('taskItem'),
  () => commands.splitListItem('listItem'),
  () => commands.splitBlock(),
])

// Whether the key leaves the page's first line for the title above it:
// ↑ from the first visual line of the first text block, or Backspace at the
// start of the first line. An empty first paragraph goes away when other
// blocks follow it; one with text goes into the title (#189). Returns false,
// or what to send with toTitle.
const atFirstLine = (e, key) => {
  if (key !== 'ArrowUp' && key !== 'Backspace') return false
  const { selection, doc } = e.state
  if (!selection.empty) return false
  const { $from } = selection
  let first = -1
  doc.descendants((node, pos) => {
    if (first >= 0) return false
    if (node.isTextblock) { first = pos; return false }
    return true
  })
  if (first < 0 || $from.start() !== first + 1) return false
  if (key === 'ArrowUp') return e.view.endOfTextblock('up') ? {} : false
  const block = $from.parent
  if ($from.depth !== 1 || $from.parentOffset !== 0) return false
  if (block.type.name === 'paragraph' && block.content.size === 0) {
    if (doc.childCount > 1) e.view.dispatch(e.state.tr.delete(0, block.nodeSize))
    return {}
  }
  // A line with text joins onto the end of the title, as if the line break
  // between them went (#189). Plain text only: a chip or a line break has no
  // place in a title, and a tag's name takes no text this way.
  if (!['paragraph', 'heading'].includes(block.type.name)) return false
  if (document.body.classList.contains('is-tag-page')) return false
  let plain = true
  block.forEach((child) => { if (!child.isText) plain = false })
  if (!plain) return false
  const tr = e.state.tr
  if (doc.childCount > 1) tr.delete(0, block.nodeSize)
  else tr.replaceWith(0, block.nodeSize, e.state.schema.nodes.paragraph.create())
  e.view.dispatch(tr)
  return { append: block.textContent }
}

// ⌘A: the text of the line under the caret, unless it is already selected
// or empty; then the key goes on and selects the whole page.
const selectLine = (e) => {
  const { $from, $to, from, to } = e.state.selection
  if (!$from.sameParent($to) || !$from.parent.isTextblock || $from.parent.content.size === 0) return false
  if (from === $from.start() && to === $from.end()) return false
  e.view.dispatch(e.state.tr.setSelection(TextSelection.create(e.state.doc, $from.start(), $from.end())))
  return true
}

// ⌘Return on plain lines: they become to-dos. Headings, lists, quotes and
// code are left alone.
const makeToDo = (e) => {
  const { $from, $to } = e.state.selection
  let plain = true
  e.state.doc.nodesBetween($from.pos, $to.pos, (node, pos, parent) => {
    if (parent === e.state.doc && node.type.name !== 'paragraph') plain = false
    return false
  })
  if (!plain || $from.depth !== 1) return false
  return e.chain().toggleTaskList().run()
}

const editor = new Editor({
  element: document.querySelector('#editor'),
  extensions: [
    StarterKit.configure({
      heading: { levels: [1, 2, 3] },
      link: { openOnClick: false },
      // Tab indents a code block's lines, ⇧Tab outdents them (#155).
      codeBlock: { enableTabIndentation: true, tabSize: 2 },
    }),
    TaskList,
    SchemaTaskItem.configure({ nested: true }),
    Placeholder.configure({
      placeholder: ({ editor: e }) => {
        if (mode === 'note') return e.isEmpty ? 'Write a note…' : ''
        return e.isEmpty ? 'Start writing, or type / for blocks' : 'Type / for blocks'
      },
      showOnlyCurrent: true,
    }),
    Mention,
    TagChips,
    BlockIDs,
    SyncedBlock,
    Markdown,
    RevealMarkdown,
    Snippets,
    SchemaTypography,
    TabStaysInEditor,
    TopLevelItemsStay,
    LinkField,
    Find,
  ],
  autofocus: false,
  editorProps: {
    attributes: { 'aria-label': 'Page', spellcheck: 'true' },
    handlePaste: (view, event) => linesPaste(editor)(view, event) || markdownPaste(editor)(view, event),
    // ⌘-click on a link opens it (#187). Without this ProseMirror's own
    // ⌘-click selects the whole block. A plain click still edits the text.
    handleClick: (_view, _pos, event) => {
      if (!(isMac ? event.metaKey : event.ctrlKey)) return false
      const href = event.target?.closest?.('a[href]')?.getAttribute('href')
      if (!href) return false
      post({ type: 'openLink', href })
      return true
    },
    handleKeyDown: (_view, event) => {
      // An open menu takes ↑ ↓ Return Esc first.
      if (isMenuOpen() && menuKeyDown(event)) return true
      if (mode === 'note' && event.key === 'Enter' && !event.isComposing && !event.altKey) {
        // The note goes with it: the last change may still be waiting.
        const submit = (asTask) => post({ type: 'submit', asTask, json: editor.getJSON() })
        if (isMac ? event.metaKey : event.ctrlKey) submit(true)
        else if (event.shiftKey) newLine(editor)
        else submit(false)
        return true
      }
      // Esc closes Find in page before it gives focus back to the app.
      if (event.key === 'Escape' && isFindOpen()) {
        closeFind(editor)
        return true
      }
      if (event.key === 'Escape') {
        post({ type: 'escape' })
        return true
      }
      const mod = isMac ? event.metaKey : event.ctrlKey
      // ↑ on the first line, or Backspace at its start, goes to the title
      // (#159); Backspace takes the line's text with it (#189).
      const toTitle = mode === 'page' && !mod && !event.altKey && !event.shiftKey && !event.isComposing && atFirstLine(editor, event.key)
      if (toTitle) {
        post({ type: 'toTitle', append: toTitle.append || '' })
        return true
      }
      // ⌘Return in a to-do ticks it (#97); on a plain line it makes the line
      // a to-do (#165).
      if (mod && !event.shiftKey && !event.altKey && event.key === 'Enter' && !event.isComposing) {
        return toggleToDos(editor) || makeToDo(editor)
      }
      // ⌘A selects the line's text first, then the whole page (#165).
      if (mod && !event.shiftKey && !event.altKey && event.key.toLowerCase() === 'a' && !event.isComposing) {
        return selectLine(editor)
      }
      // ⌘K on selected text or in a link edits the link (#161); otherwise
      // the key goes on to the app, where it opens Search.
      if (mod && !event.shiftKey && !event.altKey && event.key.toLowerCase() === 'k' && !event.isComposing) {
        return openLinkField(editor)
      }
      if (mod && !event.shiftKey && !event.altKey && event.key === '/') {
        openTurnInto(editor)
        return true
      }
      // ⌥⇧↑ / ⌥⇧↓ move the block (#156).
      if (event.altKey && event.shiftKey && !mod && (event.key === 'ArrowUp' || event.key === 'ArrowDown') && !event.isComposing) {
        return moveBlock(editor, event.key === 'ArrowUp' ? -1 : 1)
      }
      if (mod && !event.shiftKey && !event.altKey && event.key.toLowerCase() === 'd') {
        const block = blockAt(editor.state.doc, editor.state.selection.from)
        if (block) duplicate(editor, block)
        return true
      }
      return false
    },
  },
  onUpdate: ({ editor: e }) => {
    sendChange(e)
    refreshFind(e)
    // Not mid-composition: the @ and / menus wait for the finished text (#167).
    if (!e.view.composing) {
      updateMention(e)
      updateSlash(e)
    }
  },
  onSelectionUpdate: ({ editor: e }) => {
    if (!e.view.composing) {
      updateMention(e)
      updateSlash(e)
    }
    sendPosition()
  },
  onFocus: () => {
    post({ type: 'focus', focused: true })
    sendPosition()
  },
  onBlur: ({ editor: e }) => {
    restoreRevealed(e)
    flushChange(e)
    post({ type: 'focus', focused: false })
    postPosition()
  },
})

// While an input method is composing (Japanese, Chinese, Korean, dictation),
// changes from the app wait until it is done (#167): changing the document
// or the caret under a composition cancels or garbles it. Only the last call
// of each kind runs, in the order the kinds first came.
const afterComposing = new Map()
const whenComposed = (name, run) => {
  if (editor.view.composing) afterComposing.set(name, run)
  else run()
}
// ProseMirror ends a composition a moment after compositionend.
const runAfterComposing = () => {
  if (afterComposing.size === 0 && !editor.view.composing) return
  if (editor.view.composing) { setTimeout(runAfterComposing, 30); return }
  const waiting = [...afterComposing.values()]
  afterComposing.clear()
  waiting.forEach((run) => run())
  // The @ and / menus look at the finished text.
  updateMention(editor)
  updateSlash(editor)
}
editor.view.dom.addEventListener('compositionend', () => setTimeout(runAfterComposing, 30))

function showContent(json, key, position) {
  const started = performance.now()
  flushChange(editor)
  flushPosition()
  closeMenu()
  closeLinkField()
  closeFind(editor)
  handle.reset()
  if (key !== currentKey) {
    // Another page: its own document and its own undo history.
    currentKey = key
    const doc = editor.schema.nodeFromJSON(json)
    editor.view.updateState(EditorState.create({ doc, plugins: editor.state.plugins }))
    if (position) restorePosition(position)
    else window.scrollTo(0, 0)
  } else {
    editor.commands.setContent(json, { emitUpdate: false })
  }
  // Measure until the next frame is drawn, so layout is included.
  requestAnimationFrame(() => post({ type: 'loaded', ms: performance.now() - started }))
}

window.schemaEditor = {
  setContent(json, key, position) {
    whenComposed('setContent', () => showContent(json, key, position))
  },
  setMarkdown(markdown) {
    whenComposed('setContent', () => editor.commands.setContent(markdown, { emitUpdate: false, contentType: 'markdown' }))
  },
  getJSON() {
    return editor.getJSON()
  },
  getMarkdown() {
    return editor.getMarkdown()
  },
  focus(where) {
    whenComposed('focus', () => {
      if (where === 'keep') editor.view.focus()
      else editor.commands.focus(where || 'end')
    })
  },
  // Find in page (#160, #191): the app's bar drives these.
  openFind() {
    openFind(editor)
  },
  find(query) {
    setFindQuery(editor, query)
  },
  findStep(step) {
    findStep(editor, step)
  },
  closeFind(select) {
    closeFind(editor, select)
  },
  setTaskContext(context) {
    whenComposed('setTaskContext', () => setTaskContext(editor, context))
  },
  linkTask(ref, taskId) {
    whenComposed(`linkTask:${ref}`, () => linkTask(editor, ref, taskId))
  },
  setMentionContext(context) {
    setMentionContext(editor, context)
  },
  setTypography(on) {
    setTypography(on)
  },
  setSnippets(list) {
    setSnippets(list)
  },
  setSyncedBlocks(data) {
    whenComposed('setSyncedBlocks', () => {
      document.body.dataset.tagLabel = data?.tagLabel || ''
      setSyncedBlocks(editor, data, data ? `${currentKey}:${data.grouped !== false}` : null)
    })
  },
  revealPath(path) {
    whenComposed('revealPath', () => revealPath(editor, path))
  },
  setMode(next) {
    whenComposed('setMode', () => {
      mode = next === 'note' ? 'note' : 'page'
      document.body.classList.toggle('is-note', mode === 'note')
      handle.reset()
      editor.view.dispatch(editor.state.tr.setMeta('addToHistory', false))
    })
  },
}

const handle = installHandle(editor)
installTasks(editor)

// Menus opened from the handle take keys even when the text has no focus.
document.addEventListener('keydown', (event) => {
  if (editor.view.dom.contains(event.target)) return
  if (menuKeyDown(event)) event.preventDefault()
}, true)

// Clicking below the last line keeps writing there.
document.addEventListener('mousedown', (event) => {
  if (editor.view.dom.contains(event.target)) return
  if (event.target.closest?.('.schema-handle, .schema-menu')) return
  event.preventDefault()
  editor.commands.focus('end')
})

post({ type: 'ready' })
