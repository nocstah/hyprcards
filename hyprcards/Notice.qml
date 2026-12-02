import QtQuick

// Feedback text. An error sits in a surface tinted and outlined with the
// theme's urgent color while the words keep full-contrast popup text.
// Information stays plain text.
Item {
    id: root
    property var theme: null
    property var kit: null
    property string text: ""
    property bool error: false
    readonly property color urgent: theme ? theme.urgent : "#ff453a"

    function sp(n) { return theme ? theme.space(n) : n }

    visible: text.length > 0
    implicitHeight: label.implicitHeight + (error ? sp(16) : 0)

    Accessible.role: error ? Accessible.AlertMessage : Accessible.StaticText
    Accessible.name: text

    Loader {
        id: surface
        readonly property var control: root
        readonly property var theme: root.theme
        anchors.fill: parent
        z: -1
        sourceComponent: root.kit ? root.kit.noticeSurface : null
    }

    Label {
        id: label
        theme: root.theme
        anchors {
            left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter
            leftMargin: root.error ? root.sp(10) : 0; rightMargin: root.error ? root.sp(10) : 0
        }
        text: root.text
        wrapMode: Text.WordWrap
        Accessible.ignored: true
    }
}
