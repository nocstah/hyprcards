import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Hyprland
import "../hyprcards" as Hyprcards

// Standalone Wayland layer-shell popup for Hyprland.
// Uses a brief Exclusive -> OnDemand keyboard focus prime on open so
// keyboard-summoned panels take focus immediately while outside clicks dismiss cleanly.
PanelWindow {
    id: root
    required property var service
    required property var theme
    required property var kit
    property bool opened: false
    property bool focusPrimed: false
    readonly property Item contentView: content

    // Track the focused Hyprland monitor so the popup always opens where the user is working.
    readonly property string focusedMonitorName: Hyprland.focusedMonitor ? Hyprland.focusedMonitor.name : ""
    screen: {
        const screens = Quickshell.screens
        if (!screens || !screens.length) return null
        if (focusedMonitorName) {
            const match = screens.find(s => s.name === focusedMonitorName)
            if (match) return match
        }
        return screens[0]
    }

    visible: opened
    color: "transparent"
    exclusionMode: ExclusionMode.Normal
    anchors { top: true; bottom: true; left: true; right: true }

    WlrLayershell.namespace: "hyprcards"
    WlrLayershell.layer: theme && theme.layer === "top" ? WlrLayer.Top : WlrLayer.Overlay
    WlrLayershell.keyboardFocus: opened
        ? (focusPrimed ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.Exclusive)
        : WlrKeyboardFocus.None

    function open() { if (service) service.prepareOpen(root) }
    function reveal() {
        focusPrimed = false
        opened = true
        focusPrimeTimer.restart()
        Qt.callLater(content.focusEntry)
    }
    function dismiss() {
        focusPrimeTimer.stop()
        focusPrimed = false
        content.stopRecording()
        opened = false
    }
    function close() { if (service) service.dismiss(); else dismiss() }

    onOpenedChanged: if (!opened) content.stopRecording()

    Timer {
        id: focusPrimeTimer
        interval: 60
        onTriggered: if (root.opened) root.focusPrimed = true
    }

    ShortcutInhibitor {
        window: root
        enabled: root.opened && content.recordingShortcut
        onCancelled: content.stopRecording()
    }

    // Outside-click dismissal layer.
    MouseArea {
        anchors.fill: parent
        onClicked: root.close()
    }

    readonly property real pad: theme ? theme.space(14) : 14
    readonly property real edgeMargin: theme ? theme.margin : 12
    readonly property real availW: Math.max(260, width - edgeMargin * 2)
    readonly property real availH: Math.max(240, height - edgeMargin * 2)
    readonly property real cardW: Math.min(availW, theme ? theme.space(theme.popupWidth) : 440)
    readonly property real cardH: Math.min(availH, Math.min(theme ? theme.space(theme.popupMaxHeight) : 680, content.implicitHeight + pad * 2 + 2))
    readonly property string pos: theme ? theme.position : "top-right"

    Rectangle {
        id: card
        width: root.cardW
        height: Math.max(root.pad * 2 + 40, root.cardH)
        x: root.pos.endsWith("left") ? root.edgeMargin
            : root.pos.endsWith("right") ? Math.max(root.edgeMargin, root.width - width - root.edgeMargin)
            : Math.round((root.width - width) / 2)
        y: root.pos.startsWith("top") ? root.edgeMargin
            : root.pos.startsWith("bottom") ? Math.max(root.edgeMargin, root.height - height - root.edgeMargin)
            : Math.round((root.height - height) / 2)

        color: root.theme ? root.theme.popupBackground : "#1c2026"
        border.color: root.theme ? root.theme.popupBorder : "#384152"
        border.width: 1
        radius: root.theme ? root.theme.cornerRadius : 8

        // Absorb pointer clicks inside the card surface so they don't reach the dismissal overlay.
        MouseArea {
            anchors.fill: parent
            z: -1
            onClicked: mouse => mouse.accepted = true
        }

        Hyprcards.CardsContent {
            id: content
            anchors.fill: parent
            anchors.margins: root.pad
            service: root.service
            theme: root.theme
            kit: root.kit
            onCloseRequested: root.close()
        }
    }
}
