import QtQuick

// Host-agnostic focusable button. Owns keyboard focus, activation and
// accessibility metadata directly so Window.activeFocusItem is always this item,
// while delegating visual chrome and tooltips to the active host kit.
Item {
    id: root
    property var theme: null
    property var kit: null
    property string text: ""
    // Screen readers hear the target as well as the verb ("Preview Fade").
    property string accessibleName: text
    property string tooltipText: ""
    property bool selected: false
    property bool active: false
    property bool bordered: false
    property bool hasCursor: false
    property bool focusable: true
    signal clicked()

    activeFocusOnTab: focusable
    opacity: enabled ? 1 : 0.45
    implicitWidth: visual.item ? visual.item.implicitWidth : 0
    implicitHeight: visual.item ? visual.item.implicitHeight : 0

    Accessible.role: Accessible.Button
    Accessible.name: accessibleName
    Accessible.description: tooltipText
    Accessible.onPressAction: if (enabled) clicked()

    Keys.onReturnPressed: event => { if (focusable && enabled) { clicked(); event.accepted = true } }
    Keys.onEnterPressed: event => { if (focusable && enabled) { clicked(); event.accepted = true } }
    Keys.onSpacePressed: event => { if (focusable && enabled) { clicked(); event.accepted = true } }

    Loader {
        id: visual
        readonly property var control: root
        readonly property var theme: root.theme
        anchors.fill: parent
        sourceComponent: root.kit ? root.kit.button : null
    }
}
