import QtQuick
import QtQuick.Controls as Controls

// A line editor that takes text only from typed keys. An editable Qt text
// input reads the clipboard's text whenever any app copies, even while hidden,
// so this field stays read-only (no clipboard reads, no paste) and applies key
// presses itself. insert() and remove() keep maximumLength and any text
// binding working; Qt.ImhDigitsOnly drops anything but digits.
Controls.TextField {
    id: root
    property var theme: null
    property var kit: null

    readOnly: true
    cursorVisible: activeFocus
    font.family: theme ? theme.fontFamily : "monospace"
    font.pixelSize: theme ? theme.fontBody : 12
    color: theme ? theme.foreground : "#e6e9ef"
    selectionColor: theme ? theme.selectionFill : "#4089b4fa"
    selectedTextColor: theme ? theme.foreground : "#e6e9ef"
    placeholderTextColor: theme ? theme.placeholderText : "#80e6e9ef"

    leftPadding: (theme ? theme.controlPaddingX : 10) + (theme ? theme.normalBorderWidth : 1)
    rightPadding: (theme ? theme.controlPaddingX : 10) + (theme ? theme.normalBorderWidth : 1)
    topPadding: (theme ? theme.inputPaddingY : 6) + (theme ? theme.normalBorderWidth : 1)
    bottomPadding: (theme ? theme.inputPaddingY : 6) + (theme ? theme.normalBorderWidth : 1)

    Accessible.role: Accessible.EditableText
    Accessible.readOnly: false

    background: Loader {
        readonly property var control: root
        readonly property var theme: root.theme
        sourceComponent: root.kit ? root.kit.inputBackground : null
    }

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
