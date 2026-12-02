import QtQuick

// Focusable labeled toggle row. Owns keyboard focus, activation and
// accessibility properties directly; delegates surface and switch rendering
// to the host kit.
Item {
    id: root
    property var theme: null
    property var kit: null
    property string label: ""
    property string description: ""
    property bool checked: false
    signal clicked()

    activeFocusOnTab: true
    opacity: enabled ? 1 : 0.45
    implicitWidth: visual.item ? visual.item.implicitWidth : 0
    implicitHeight: visual.item ? visual.item.implicitHeight : 0

    Accessible.role: Accessible.CheckBox
    Accessible.checkable: true
    Accessible.checked: checked
    Accessible.name: label
    Accessible.description: description
    Accessible.onPressAction: if (enabled) clicked()
    Accessible.onToggleAction: if (enabled) clicked()

    Keys.onReturnPressed: event => { if (enabled) { clicked(); event.accepted = true } }
    Keys.onEnterPressed: event => { if (enabled) { clicked(); event.accepted = true } }
    Keys.onSpacePressed: event => { if (enabled) { clicked(); event.accepted = true } }

    Loader {
        id: visual
        readonly property var control: root
        readonly property var theme: root.theme
        anchors.fill: parent
        sourceComponent: root.kit ? root.kit.toggle : null
    }
}
