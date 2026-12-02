import QtQuick
import qs.Commons
import qs.Commons as Commons
import qs.Ui as Ui

// Native Omarchy qs.Ui visual delegates for Hyprcards controls.
// Each inner delegate leaves keyboard focus on its outer Hyprcards wrapper so
// Window.activeFocusItem and focus navigation stay consistent across hosts.
QtObject {
    id: root

    property Component button: Component {
        Ui.Button {
            readonly property var control: parent ? parent.control : null
            text: control ? control.text : ""
            tooltipText: control ? control.tooltipText : ""
            selected: control ? control.selected : false
            active: control ? control.active : false
            bordered: control ? control.bordered : false
            hasCursor: control ? (control.hasCursor || control.activeFocus) : false
            focusable: false
            activeFocusOnTab: false
            onClicked: if (control && control.enabled) control.clicked()
        }
    }

    property Component cursorSurface: Component {
        Ui.CursorSurface {
            readonly property var control: parent ? parent.control : null
            hasCursor: control ? control.activeFocus : false
            current: control ? control.selected : false
        }
    }

    property Component inputBackground: Component {
        Ui.BorderSurface {
            readonly property var control: parent ? parent.control : null
            readonly property bool focused: control ? control.activeFocus : false
            readonly property bool hot: control ? control.hovered : false
            readonly property color fg: Commons.Color.foreground
            readonly property color acc: Commons.Color.accent
            color: Style.controlFill(focused, hot, fg, acc)
            borderSpec: Border.controlSpec(focused ? "focus" : (hot ? "hover-cursor" : "normal"), fg, acc)
            radius: Style.cornerRadius
        }
    }

    property Component noticeSurface: Component {
        Ui.BorderSurface {
            readonly property var control: parent ? parent.control : null
            readonly property bool isError: control ? control.error : false
            readonly property color urgent: Commons.Color.urgent
            radius: Style.cornerRadius
            color: isError ? Style.selectedFillFor(urgent, urgent, urgent) : "transparent"
            borderSpec: isError ? Border.controlSpec("normal", urgent, urgent, urgent) : Border.none()
        }
    }

    property Component toggle: Component {
        Ui.Toggle {
            readonly property var control: parent ? parent.control : null
            activeFocusOnTab: false
            hasCursor: control ? control.activeFocus : false
            label: control ? control.label : ""
            description: control ? control.description : ""
            checked: control ? control.checked : false
            foreground: Commons.Color.popups.text
            onClicked: if (control && control.enabled) control.clicked()
        }
    }
}
