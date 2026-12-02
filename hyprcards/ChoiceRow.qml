import QtQuick
import Quickshell

// One row the keyboard and the pointer share. Its highlight follows focus
// only: real pointer movement, filtered by PointerMoveGate, moves focus to
// the row instead of painting a second highlight beside the keyboard's.
Item {
    id: root
    property var theme: null
    property var kit: null
    property string title: ""
    property string detail: ""
    property bool selected: false
    // A row that is one choice of several reports whether it is the chosen one.
    property bool checkable: false
    property bool showIcon: false
    property string appIcon: ""
    // The panel's gate; while it is paused (someone is typing or recording a
    // shortcut) the pointer only reports pointed() and never takes focus.
    property var pointerGate: null
    property bool followPointer: true
    signal activated()
    signal pointed()

    function sp(n) { return theme ? theme.space(n) : n }

    implicitHeight: labels.implicitHeight + sp(16)
    activeFocusOnTab: true
    opacity: enabled ? 1 : 0.45

    Accessible.role: checkable ? Accessible.RadioButton : Accessible.Button
    Accessible.checkable: checkable
    Accessible.checked: checkable && selected
    Accessible.name: title + (detail ? ", " + detail : "")
    Accessible.onPressAction: if (enabled) root.activated()

    Keys.onReturnPressed: event => { if (enabled) { root.activated(); event.accepted = true } }
    Keys.onEnterPressed: event => { if (enabled) { root.activated(); event.accepted = true } }
    Keys.onSpacePressed: event => { if (enabled) { root.activated(); event.accepted = true } }
    onPointed: if (followPointer && !(pointerGate && pointerGate.paused) && !activeFocus) forceActiveFocus()

    Loader {
        id: surface
        readonly property var control: root
        readonly property var theme: root.theme
        anchors.fill: parent
        z: -1
        sourceComponent: root.kit ? root.kit.cursorSurface : null
    }

    Column {
        id: labels
        anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; margins: root.sp(10) }
        anchors.leftMargin: root.sp(root.showIcon ? 38 : 10)
        spacing: root.sp(3)
        Label { theme: root.theme; width: parent.width; text: root.title; font.bold: root.selected }
        Label { theme: root.theme; width: parent.width; text: root.detail; visible: text.length > 0; font.pixelSize: root.theme ? root.theme.fontBodySmall : 11 }
    }

    Image {
        id: icon
        visible: root.showIcon
        anchors { left: parent.left; leftMargin: root.sp(10); verticalCenter: parent.verticalCenter }
        width: root.sp(20)
        height: width
        sourceSize.width: width * 2
        sourceSize.height: height * 2
        source: !root.showIcon ? ""
            : root.appIcon.startsWith("/") ? "file://" + root.appIcon.split("/").map(encodeURIComponent).join("/")
            : Quickshell.iconPath(root.appIcon || "application-x-executable", true)
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        Accessible.ignored: true
        Rectangle {
            anchors.centerIn: parent
            width: parent.width
            height: parent.height * 0.8
            visible: icon.status !== Image.Ready
            color: "transparent"
            border.color: root.theme ? root.theme.popupText : "#e6e9ef"
            radius: Math.min(root.theme ? root.theme.cornerRadius : 6, root.sp(2))
            Rectangle { x: 1; y: root.sp(5); width: parent.width - 2; height: 1; color: root.theme ? root.theme.popupText : "#e6e9ef" }
        }
    }

    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
        onClicked: if (root.enabled) root.activated()
        onPositionChanged: mouse => { if (!root.pointerGate || root.pointerGate.moved(root, mouse)) root.pointed() }
    }
}
