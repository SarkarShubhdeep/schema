// Tab and Shift-Tab stay in the editor (#155). Lists indent and outdent
// with them, and code blocks indent their lines. Wherever neither applies
// (the first to-do of a list, a paragraph, a heading) the key does nothing,
// instead of WebKit moving focus out of the page to the next control, such
// as a to-do's own checkbox. Checkboxes are also left out of the Tab order
// (see SchemaTaskItem in editor.js).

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
