import QtQuick

// Mutually-exclusive chip row. Presents a single Tab stop; once focused,
// Left/Right or h/l moves the active chip and Enter/Space activates it.
Row {
    id: root
    property var theme: null
    property var kit: null
    property var options: []
    property string value: ""
    property bool focusable: true
    property int _focusedIndex: -1

    signal changed(string value)

    spacing: theme ? theme.optionSpacing : 6
    activeFocusOnTab: focusable

    function optionValue(o) {
        return (o && typeof o === "object") ? String(o.value) : String(o)
    }
    function optionLabel(o) {
        return (o && typeof o === "object" && o.label !== undefined) ? String(o.label) : String(o)
    }
    function optionTooltip(o) {
        return (o && typeof o === "object" && o.tooltip) ? String(o.tooltip) : ""
    }
    function selectedOptionIndex() {
        for (let i = 0; i < options.length; i++)
            if (optionValue(options[i]) === value) return i
        return -1
    }
    function activateFocused() {
        if (_focusedIndex < 0 || _focusedIndex >= options.length) return
        root.changed(optionValue(options[_focusedIndex]))
    }

    onActiveFocusChanged: {
        if (activeFocus) {
            const idx = selectedOptionIndex()
            _focusedIndex = idx < 0 ? 0 : idx
        } else {
            _focusedIndex = -1
        }
    }

    Keys.priority: Keys.BeforeItem
    Keys.onPressed: function(event) {
        const left = event.key === Qt.Key_Left || event.text === "h"
        const right = event.key === Qt.Key_Right || event.text === "l"
        const goLeft = LayoutMirroring.enabled ? right : left
        const goRight = LayoutMirroring.enabled ? left : right
        if (goLeft) {
            _focusedIndex = Math.max(0, (_focusedIndex < 0 ? 0 : _focusedIndex) - 1)
            event.accepted = true
        } else if (goRight) {
            const max = Math.max(0, options.length - 1)
            _focusedIndex = Math.min(max, (_focusedIndex < 0 ? 0 : _focusedIndex) + 1)
            event.accepted = true
        } else if (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space) {
            activateFocused()
            event.accepted = true
        }
    }

    Repeater {
        model: root.options
        delegate: Item {
            id: chip
            required property var modelData
            required property int index
            readonly property string text: root.optionLabel(modelData)
            readonly property string tooltipText: root.optionTooltip(modelData)
            readonly property bool selected: root.optionValue(modelData) === root.value
            readonly property bool active: false
            readonly property bool bordered: true
            readonly property bool hasCursor: root.activeFocus && root._focusedIndex === index
            readonly property bool focusable: false
            function clicked() { if (root.enabled) root.changed(root.optionValue(modelData)) }
            implicitWidth: visual.item ? visual.item.implicitWidth : 0
            implicitHeight: visual.item ? visual.item.implicitHeight : 0
            Loader {
                id: visual
                readonly property var control: chip
                readonly property var theme: root.theme
                anchors.fill: parent
                sourceComponent: root.kit ? root.kit.button : null
            }
        }
    }
}
