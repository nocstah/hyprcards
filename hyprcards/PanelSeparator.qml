import QtQuick

// 1px hairline divider between panel sections.
Rectangle {
    id: root
    property var theme: null
    property color foreground: theme ? theme.foreground : "#e6e9ef"
    property real strength: 0.12
    width: parent ? parent.width : implicitWidth
    implicitWidth: 100
    implicitHeight: 1
    height: 1
    color: Qt.rgba(foreground.r, foreground.g, foreground.b, strength)
}
