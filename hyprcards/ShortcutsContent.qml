import QtQuick
import QtQuick.Layouts

ColumnLayout {
    id: root
    required property var service
    required property var theme
    required property var kit
    readonly property var bindingData: service && service.snapshot && service.snapshot.shortcuts ? service.snapshot.shortcuts : ({available: false, rows: [], occupied: []})
    readonly property var rows: Array.isArray(bindingData.rows) ? bindingData.rows : []
    readonly property var occupied: Array.isArray(bindingData.occupied) ? bindingData.occupied : []
    property string selectedId: ""
    readonly property var selected: rows.find(r => r.id === selectedId) || null
    property int candidateMask: 0
    property string candidateKey: ""
    property string error: ""
    property bool recording: false
    // The panel's PointerMoveGate, shared with the other rows.
    property var pointerGate: null
    readonly property string conflictError: selected ? conflict(candidateMask, candidateKey) : ""
    signal revealEditor(var item)


    spacing: theme.space(8)
    function chord(mask, key) {
        let names = []
        if (mask & 64) names.push("Super")
        if (mask & 4) names.push("Ctrl")
        if (mask & 8) names.push("Alt")
        if (mask & 1) names.push("Shift")
        names.push(key === "space" ? "Space" : key)
        return names.join("+")
    }
    function choose(row) {
        selectedId = row.id
        candidateMask = row.mask
        candidateKey = row.key
        recording = false
        error = ""
        Qt.callLater(function() { if (!root.recording) recorder.forceActiveFocus(); root.revealEditor(editorBlock) })
    }
    function conflict(mask, key) {
        const needle = (key || "").toLowerCase()
        const found = occupied.find(b => b.id !== selectedId && (!b.submap || b.universal) && b.mask === mask && (b.keycode || (b.key || "").toLowerCase() === needle))
        return found ? (found.keycode ? "These modifiers include a physical-key binding. Choose different modifiers." : "Used by " + found.label + ". Choose another shortcut.") : ""
    }
    function capture(event) {
        event.accepted = true
        if (event.isAutoRepeat) return
        if ([Qt.Key_Control, Qt.Key_Shift, Qt.Key_Alt, Qt.Key_Meta, Qt.Key_AltGr,
             Qt.Key_Super_L, Qt.Key_Super_R, Qt.Key_Hyper_L, Qt.Key_Hyper_R].indexOf(event.key) >= 0) return
        if (event.key === Qt.Key_Escape && event.modifiers === Qt.NoModifier) { recording = false; return }
        let mask = 0
        if (event.modifiers & Qt.MetaModifier) mask |= 64
        if (event.modifiers & Qt.ControlModifier) mask |= 4
        if (event.modifiers & Qt.AltModifier) mask |= 8
        if (event.modifiers & Qt.ShiftModifier) mask |= 1
        if (!(mask & 76)) { error = "Include Super, Ctrl or Alt."; return }
        let key = ""
        if ((event.key >= Qt.Key_A && event.key <= Qt.Key_Z) || (event.key >= Qt.Key_0 && event.key <= Qt.Key_9)) key = String.fromCharCode(event.key)
        else if (event.key >= Qt.Key_F1 && event.key <= Qt.Key_F35) key = "F" + (event.key - Qt.Key_F1 + 1)
        else {
            const keys = {}
            keys[Qt.Key_Space] = "space"; keys[Qt.Key_Escape] = "Escape"
            keys[Qt.Key_Return] = "Return"; keys[Qt.Key_Enter] = "Return"; keys[Qt.Key_Tab] = "Tab"; keys[Qt.Key_Backtab] = "Tab"
            keys[Qt.Key_Backspace] = "BackSpace"; keys[Qt.Key_Delete] = "Delete"
            keys[Qt.Key_Insert] = "Insert"; keys[Qt.Key_Home] = "Home"; keys[Qt.Key_End] = "End"
            keys[Qt.Key_PageUp] = "Prior"; keys[Qt.Key_PageDown] = "Next"
            keys[Qt.Key_Left] = "Left"; keys[Qt.Key_Right] = "Right"; keys[Qt.Key_Up] = "Up"; keys[Qt.Key_Down] = "Down"
            key = keys[event.key] || ""
        }
        if (!key) { error = "Use a letter, number, function key or navigation key."; return }
        candidateMask = mask; candidateKey = key
        error = ""
        recording = false
    }
    onVisibleChanged: if (!visible) recording = false
    onRecordingChanged: {
        if (recording) captureSink.forceActiveFocus()
        else if (captureSink.activeFocus) recorder.forceActiveFocus()
    }
    Connections {
        target: root.service
        function onPageChanged() { if (root.service.page !== "shortcuts") { root.recording = false; root.selectedId = "" } }
    }
    Label { theme: root.theme; Layout.fillWidth: true; text: root.bindingData.available ? "Choose an action to change its shortcut." : "Update Hyprflip’s guided setup to enable shortcut editing." }
    ColumnLayout {
        id: editorBlock
        visible: root.selected !== null
        Layout.fillWidth: true
        spacing: root.theme.space(8)
        Label { theme: root.theme; text: root.selected && root.selected.label ? root.selected.label : ""; font.bold: true; Layout.fillWidth: true }
        Label { theme: root.theme; text: root.recording ? "Press your new shortcut. Escape cancels." : root.chord(root.candidateMask, root.candidateKey); Layout.fillWidth: true }
        Notice { theme: root.theme; kit: root.kit; text: root.error || (root.recording ? "" : root.conflictError); error: true; Layout.fillWidth: true }
        Flow {
            Layout.fillWidth: true
            spacing: root.theme.space(6)
            Action {
                theme: root.theme
                kit: root.kit
                id: recorder
                text: root.recording ? "Listening…" : "Record shortcut"
                selected: root.recording
                onClicked: { root.error = ""; root.recording = true; captureSink.forceActiveFocus() }
                // A plain focus target while listening so button Space and Return
                // handlers do not swallow chords such as Super+Ctrl+Alt+Space or Return.
                Item {
                    id: captureSink
                    width: 0; height: 0
                    Keys.priority: Keys.BeforeItem
                    Keys.onPressed: event => { if (root.recording) root.capture(event); else event.accepted = false }
                    onActiveFocusChanged: if (!activeFocus && root.recording) root.recording = false
                }
            }
            Action {
                theme: root.theme
                kit: root.kit
                text: "Use default"
                onClicked: { if (!root.selected) return; root.recording = false; root.candidateMask = root.selected.default_mask; root.candidateKey = root.selected.default_key; root.error = "" }
            }
            Action {
                theme: root.theme
                kit: root.kit
                text: "Save shortcut"
                enabled: !root.recording && !root.error && !root.conflictError && !!root.selected && root.candidateKey.length > 0 && (root.candidateMask !== root.selected.mask || root.candidateKey.toLowerCase() !== (root.selected.key || "").toLowerCase())
                onClicked: root.service.run("shortcut", {binding: root.selectedId, mask: root.candidateMask, key: root.candidateKey})
            }
            Action { theme: root.theme; kit: root.kit; text: "Cancel"; onClicked: { root.recording = false; root.selectedId = "" } }
        }
        PanelSeparator { theme: root.theme; Layout.fillWidth: true }
    }
    Repeater {
        model: root.rows
        ChoiceRow {
            theme: root.theme
            kit: root.kit
            required property var modelData
            Layout.fillWidth: true
            title: modelData.label || ""
            // A key another module claims (Hyprflip's hyprflip_claimed_keys) is that module's to change.
            detail: (modelData.shortcut || "") + (modelData.owner ? " · Set by " + modelData.owner
                                          : modelData.editable ? "" : " · Not editable here")
            selected: modelData.id === root.selectedId
            enabled: modelData.editable === true
            pointerGate: root.pointerGate
            onActivated: root.choose(modelData)
        }
    }
}
