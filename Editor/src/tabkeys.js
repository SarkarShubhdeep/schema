// Tab and Shift-Tab stay in the editor (#155). Lists indent and outdent
// with them, and code blocks indent their lines. Wherever neither applies
// (the first to-do of a list, a paragraph, a heading) the key does nothing,
// instead of WebKit moving focus out of the page to the next control, such
// as a to-do's own checkbox. Checkboxes are also left out of the Tab order
// (see SchemaTaskItem in editor.js).
//
// ⇧Tab on a top-level list item or to-do leaves it as it is (#165), as in
// Notion: there is no level to go out to, and lifting it out of the list
// would take its checkbox or bullet away.

import { Extension } from '@tiptap/core'

// Runs after the list and code block bindings, which handle the key when they can.
export const TabStaysInEditor = Extension.create({
  name: 'schemaTabStaysInEditor',
  priority: 1,

  addKeyboardShortcuts() {
    // While an input method is composing, the key is the input method's.
    const swallow = ({ editor }) => !editor.view.composing
    return { Tab: swallow, 'Shift-Tab': swallow }
  },
})

// Before the list keymaps, which would lift a top-level item out of its list.
export const TopLevelItemsStay = Extension.create({
  name: 'schemaTopLevelItemsStay',
  priority: 200,

  addKeyboardShortcuts() {
    return {
      'Shift-Tab': ({ editor }) => {
        if (editor.view.composing) return false
        const { $from } = editor.state.selection
        if ($from.parent.type.name === 'codeBlock') return false
        for (let d = $from.depth; d > 0; d--) {
          const name = $from.node(d).type.name
          if (name === 'taskItem' || name === 'listItem') return d === 2
        }
        return false
      },
    }
  },
})
