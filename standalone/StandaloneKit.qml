import QtQuick
import QtQuick.Controls as Controls

// Pure QtQuick visual delegates for standalone Hyprcards (zero Omarchy dependencies).
QtObject {
    id: root

    property Component button: Component {
        Rectangle {
            id: btn
            readonly property var control: parent ? parent.control : null
            readonly property var theme: parent ? parent.theme : null
            readonly property bool focused: control ? !!control.activeFocus : false
            readonly property bool selected: control ? !!control.selected : false
            readonly property bool active: control ? !!control.active : false
            readonly property bool bordered: control ? !!control.bordered : false
            readonly property bool hasCursor: control ? !!control.hasCursor : false
            readonly property bool hot: mouse.containsMouse || hasCursor || focused
            readonly property real padX: theme ? theme.controlPaddingX : 10
            readonly property real padY: theme ? theme.controlPaddingY : 5

            implicitWidth: label.implicitWidth + padX * 2 + 2
            implicitHeight: label.implicitHeight + padY * 2 + 2
            radius: theme ? theme.cornerRadius : 6

            color: mouse.pressed ? (theme ? theme.pressedFill : "#2effffff")
                : focused ? (theme ? theme.focusFill : "#20ffffff")
                : hot ? (theme ? theme.hoverFill : "#1affffff")
                : (selected || active) ? (theme ? theme.selectedFill : "#3389b4fa")
                : (bordered ? (theme ? theme.normalFill : "#0affffff") : "transparent")

            border.width: (focused || hot || selected || bordered) ? (theme ? theme.normalBorderWidth : 1) : 0
            border.color: focused ? (theme ? theme.focusBorder : "#89b4fa")
                : hot ? (theme ? theme.hoverBorder : "#88ffffff")
                : selected ? (theme ? theme.selectedBorder : "#aa89b4fa")
                : bordered ? (theme ? theme.normalBorder : "#44ffffff")
                : "transparent"

            scale: mouse.pressed ? 0.97 : 1.0
            Behavior on color { ColorAnimation { duration: btn.theme ? btn.theme.duration(110) : 110 } }
            Behavior on scale { NumberAnimation { duration: btn.theme ? btn.theme.duration(140) : 140; easing.type: Easing.OutQuad } }

            Text {
                id: label
                anchors.centerIn: parent
                text: btn.control ? btn.control.text : ""
                textFormat: Text.PlainText
                color: btn.theme ? btn.theme.foreground : "#e6e9ef"
                font.family: btn.theme ? btn.theme.fontFamily : "monospace"
                font.pixelSize: btn.theme ? btn.theme.fontBody : 12
                font.bold: btn.selected
            }

            Controls.ToolTip {
                visible: !!btn.control && btn.control.tooltipText !== "" && mouse.containsMouse
                text: btn.control ? btn.control.tooltipText : ""
                delay: 400
                padding: 0
                background: Rectangle {
                    color: btn.theme ? btn.theme.tooltipBackground : "#111418"
                    border.color: btn.theme ? btn.theme.tooltipBorder : "#454f63"
                    border.width: 1
                    radius: Math.min(4, btn.theme ? btn.theme.cornerRadius : 4)
                }
                contentItem: Text {
                    textFormat: Text.PlainText
                    text: btn.control ? btn.control.tooltipText : ""
                    color: btn.theme ? btn.theme.tooltipText : "#f3f5f8"
                    font.family: btn.theme ? btn.theme.fontFamily : "monospace"
                    font.pixelSize: btn.theme ? btn.theme.fontBodySmall : 11
                    leftPadding: btn.theme ? btn.theme.space(8) : 8
                    rightPadding: btn.theme ? btn.theme.space(8) : 8
                    topPadding: btn.theme ? btn.theme.space(5) : 5
                    bottomPadding: btn.theme ? btn.theme.space(5) : 5
                }
            }

            MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: if (btn.control && btn.control.enabled) btn.control.clicked()
            }
        }
    }

    property Component cursorSurface: Component {
        Rectangle {
            id: surface
            readonly property var control: parent ? parent.control : null
            readonly property var theme: parent ? parent.theme : null
            readonly property bool focused: control ? !!control.activeFocus : false
            readonly property bool current: control ? !!control.selected : false

            radius: theme ? theme.cornerRadius : 6
            color: focused ? (theme ? theme.hoverFill : "#1affffff")
                : current ? (theme ? theme.selectedFill : "#3389b4fa")
                : "transparent"
            border.width: (focused || current) ? (theme ? theme.normalBorderWidth : 1) : 0
            border.color: focused ? (theme ? theme.focusBorder : "#89b4fa")
                : current ? (theme ? theme.selectedBorder : "#aa89b4fa")
                : "transparent"

            Behavior on color { ColorAnimation { duration: surface.theme ? surface.theme.duration(60) : 60 } }
        }
    }

    property Component inputBackground: Component {
        Rectangle {
            id: bg
            readonly property var control: parent ? parent.control : null
            readonly property var theme: parent ? parent.theme : null
            readonly property bool focused: control ? !!control.activeFocus : false
            readonly property bool hot: control ? !!control.hovered : false

            radius: theme ? theme.cornerRadius : 6
            color: focused ? (theme ? theme.focusFill : "#1cffffff")
                : hot ? (theme ? theme.hoverFill : "#14ffffff")
                : (theme ? theme.normalFill : "#0affffff")
            border.width: theme ? theme.normalBorderWidth : 1
            border.color: focused ? (theme ? theme.focusBorder : "#89b4fa")
                : hot ? (theme ? theme.hoverBorder : "#66ffffff")
                : (theme ? theme.normalBorder : "#44ffffff")
        }
    }

    property Component noticeSurface: Component {
        Rectangle {
            readonly property var control: parent ? parent.control : null
            readonly property var theme: parent ? parent.theme : null
            readonly property bool isError: control ? !!control.error : false

            radius: theme ? theme.cornerRadius : 6
            color: isError ? (theme ? theme.urgentFill : "#28ff453a") : "transparent"
            border.width: isError ? (theme ? theme.normalBorderWidth : 1) : 0
            border.color: isError ? (theme ? theme.urgentBorder : "#aaff453a") : "transparent"
        }
    }

    property Component toggle: Component {
        Rectangle {
            id: row
            readonly property var control: parent ? parent.control : null
            readonly property var theme: parent ? parent.theme : null
            readonly property bool focused: control ? !!control.activeFocus : false
            readonly property bool checked: control ? !!control.checked : false
            readonly property bool hot: mouse.containsMouse || focused
            readonly property bool pill: (theme ? theme.cornerRadius : 6) > 0
            function sp(n) { return theme ? theme.space(n) : n }

            implicitWidth: sp(240)
            implicitHeight: Math.max(sp(52), content.implicitHeight + sp(16))
            radius: theme ? theme.cornerRadius : 6

            color: focused ? (theme ? theme.focusFill : "#20ffffff")
                : hot ? (theme ? theme.hoverFill : "#14ffffff")
                : (theme ? theme.normalFill : "#0affffff")
            border.width: theme ? theme.normalBorderWidth : 1
            border.color: focused ? (theme ? theme.focusBorder : "#89b4fa")
                : hot ? (theme ? theme.hoverBorder : "#66ffffff")
                : (theme ? theme.normalBorder : "#33ffffff")

            Behavior on color { ColorAnimation { duration: row.theme ? row.theme.duration(100) : 100 } }

            Row {
                id: content
                anchors { left: parent.left; right: parent.right; verticalCenter: parent.verticalCenter; leftMargin: row.sp(12); rightMargin: row.sp(12) }
                spacing: row.sp(12)

                Column {
                    width: parent.width - track.width - parent.spacing
                    spacing: row.sp(3)
                    anchors.verticalCenter: parent.verticalCenter

                    Text {
                        width: parent.width
                        textFormat: Text.PlainText
                        text: row.control ? row.control.label : ""
                        color: row.theme ? row.theme.popupText : "#e6e9ef"
                        font.family: row.theme ? row.theme.fontFamily : "monospace"
                        font.pixelSize: row.theme ? row.theme.fontSubtitle : 12
                        font.bold: true
                        elide: Text.ElideRight
                    }
                    Text {
                        width: parent.width
                        textFormat: Text.PlainText
                        visible: text !== ""
                        text: row.control ? row.control.description : ""
                        color: row.theme ? row.theme.secondaryText : "#b0e6e9ef"
                        font.family: row.theme ? row.theme.fontFamily : "monospace"
                        font.pixelSize: row.theme ? row.theme.fontCaption : 11
                        wrapMode: Text.WordWrap
                    }
                }

                Rectangle {
                    id: track
                    width: row.sp(38)
                    height: row.sp(22)
                    radius: row.pill ? height / 2 : 2
                    anchors.verticalCenter: parent.verticalCenter
                    color: row.checked ? (row.theme ? row.theme.accent : "#89b4fa")
                        : (row.theme ? row.theme.normalFill : "#18ffffff")
                    border.width: 1
                    border.color: row.checked ? (row.theme ? row.theme.accent : "#89b4fa")
                        : (row.theme ? row.theme.normalBorder : "#66ffffff")
                    Behavior on color { ColorAnimation { duration: row.theme ? row.theme.duration(120) : 120 } }

                    Rectangle {
                        id: knob
                        width: track.height - 6
                        height: width
                        radius: row.pill ? width / 2 : 1
                        y: 3
                        x: row.checked ? track.width - width - 3 : 3
                        color: row.checked ? (row.theme ? row.theme.popupBackground : "#1c2026")
                            : (row.theme ? row.theme.foreground : "#e6e9ef")
                        Behavior on x { NumberAnimation { duration: row.theme ? row.theme.duration(120) : 120; easing.type: Easing.OutQuad } }
                    }
                }
            }

            MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: if (row.control && row.control.enabled) row.control.clicked()
            }
        }
    }
}
