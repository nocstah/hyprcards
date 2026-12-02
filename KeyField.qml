import QtQuick
import qs.Ui as Ui

// A line editor that takes text only from typed keys. An editable Qt text
// input reads the clipboard's text whenever any app copies, even while hidden,
// so this field stays read-only (no clipboard reads, no paste) and applies key
// presses itself. insert() and remove() keep maximumLength and any text
// binding working; Qt.ImhDigitsOnly drops anything but digits.
Ui.TextField {
    id: root
    readOnly: true
    cursorVisible: activeFocus
    Accessible.role: Accessible.EditableText
    Accessible.readOnly: false
    function removeSelection() {
        if (selectionStart === selectionEnd) return false
        remove(selectionStart, selectionEnd)
        return true
    }
    Keys.onPressed: event => {
        if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter) {
            accepted(); event.accepted = true
        } else if (event.key === Qt.Key_Backspace || event.key === Qt.Key_Delete) {
            if (!removeSelection()) {
                const back = event.key === Qt.Key_Backspace
                const at = cursorPosition
                if (back && at > 0) {
                    remove(at - (at > 1 && /[\udc00-\udfff]/.test(text[at - 1]) && /[\ud800-\udbff]/.test(text[at - 2]) ? 2 : 1), at)
                } else if (!back && at < length) {
                    remove(at, at + (at + 1 < length && /[\ud800-\udbff]/.test(text[at]) && /[\udc00-\udfff]/.test(text[at + 1]) ? 2 : 1))
                }
            }
            event.accepted = true
        } else if (event.key === Qt.Key_Left || event.key === Qt.Key_Right) {
            // Stop boundary arrows from bubbling to PanelKeyCatcher and moving focus out of the field.
            const atStart = selectionStart === selectionEnd && cursorPosition === 0
            const atEnd = selectionStart === selectionEnd && cursorPosition === length
            const atEdge = LayoutMirroring.enabled
                ? (event.key === Qt.Key_Right ? atStart : atEnd)
                : (event.key === Qt.Key_Left ? atStart : atEnd)
            if (atEdge) event.accepted = true
        } else if (!(event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier))) {
            const printable = event.text.replace(/[\u0000-\u001f\u007f]/g, "")
            if (!printable) return
            // Consume rejected printable keys (such as letters in a digits-only field) so PanelKeyCatcher never steals them.
            event.accepted = true
            const typed = inputMethodHints & Qt.ImhDigitsOnly ? printable.replace(/\D/g, "") : printable
            if (!typed) return
            removeSelection()
            insert(cursorPosition, typed)
        }
    }
}
