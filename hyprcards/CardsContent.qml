import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import QtQuick.Controls as Controls

FocusScope {
    id: root
    required property var service
    required property var theme
    required property var kit
    signal closeRequested()
    readonly property string appName: service && service.appName ? service.appName : "Hyprcards"
    readonly property string desktopName: service && service.desktopName ? service.desktopName : "Hyprland"

    readonly property var snapshotData: service ? service.snapshot : ({})
    readonly property var caps: snapshotData.capabilities || ({})
    readonly property int maxPanes: caps.max_panes || 3
    readonly property var durationMs: snapshotData.duration_ms
    readonly property var card: service ? service.currentCard : null
    readonly property bool busy: service ? service.busy : false
    readonly property var question: service ? service.question : null
    readonly property string page: service ? service.page : "cards"
    // Saving a preference keeps the page in place; anything else shows progress.
    readonly property bool quietBusy: busy && !!service && service.quiet && !service.installing
    readonly property bool showProgress: busy && !quietBusy && !question
    readonly property bool pageVisible: !showProgress && !question
    property string paneAddress: ""
    property string paneCardKey: ""
    // The card whose Ungroup is waiting for confirmation.
    property string ungroupKey: ""
    readonly property bool confirmUngroup: ungroupKey !== "" && !!card && card.key === ungroupKey && page === "edit"
    // Newer helpers ungroup from any side (capabilities.ungroup_any_face).
    // Older ones offer it only on a side that holds a single app, so send
    // Ungroup through one: the shown side if it qualifies, otherwise the first.
    readonly property int ungroupFace: {
        if (!card) return -1
        if (snapshotData.capabilities && snapshotData.capabilities.ungroup_any_face) return card.active
        const shown = card.faces.find(f => f.index === card.active)
        if (shown && shown.panes.length === 1) return shown.index
        const single = card.faces.find(f => f.panes.length === 1)
        return single ? single.index : -1
    }
    readonly property string ungroupShortcut: ((snapshotData.shortcuts && Array.isArray(snapshotData.shortcuts.rows) ? snapshotData.shortcuts.rows : []).find(r => r.id === "unpair") || {shortcut: ""}).shortcut
    property string filter: ""
    property int cursor: 0
    property int choiceCursor: 0
    property bool advanced: false
    // The last control the keyboard or pointer focused, so focus can come back
    // to it when the helper replaces the rows or the panel returns after an edit.
    property var lastFocus: null
    // Set when focus fell out of the page by itself (rows rebuilt, a page
    // hidden), not when the panel put it on the key catcher on purpose.
    property bool focusLost: false
    property bool placingFocus: false
    readonly property bool recordingShortcut: shortcutSettings.recording
    readonly property bool typing: recordingShortcut || search.activeFocus || nameInput.activeFocus || duration.activeFocus
    function stopRecording() { shortcutSettings.recording = false }
    readonly property string filterLower: filter.toLowerCase()
    readonly property var savedRows: (snapshotData.saved || []).filter(row => ((row.name || "") + " " + (row.description || "")).toLowerCase().includes(filterLower))
    readonly property bool hasSavedCards: (snapshotData.saved || []).length > 0
    // OmaRelay's card templates for the space in Herdr (Service.templates), listed after the saved cards under one
    // search and one cursor. All of OmaRelay's text goes through Label, as plain text.
    readonly property var tplAnswer: service ? service.templates : null
    readonly property var tplSpace: tplAnswer && tplAnswer.space && typeof tplAnswer.space.id === "string" ? tplAnswer.space : null
    readonly property string tplCode: tplAnswer && typeof tplAnswer.spaceCode === "string" ? tplAnswer.spaceCode : ""
    // Absent with no answer, or with nothing to apply to.
    readonly property bool templatesShown: !!tplAnswer && (!!tplSpace || ["", "no_workspace", "herdr_unreachable", "unknown_workspace", "ambiguous_label"].indexOf(tplCode) < 0)
    readonly property var validTemplates: !tplSpace ? [] : (tplAnswer.templates || [])
        .filter(t => !!t && !t.bad && typeof t.name === "string" && Array.isArray(t.faces) && t.faces.every(f => Array.isArray(f))
                && service.templateArgsValid(t.id, t.token, tplSpace.id))
    readonly property var templateRows: !filterLower ? validTemplates
        : validTemplates.filter(t => (t.name + " " + t.faces.map(f => f.join(" ")).join(" ") + " " + (t.description || "") + " template").toLowerCase().includes(filterLower))
    readonly property var libraryRows: savedRows.map(r => ({kind: "saved", row: r})).concat(templateRows.map(t => ({kind: "template", row: t})))
    readonly property bool hasLibrary: hasSavedCards || validTemplates.length > 0
    // {id, token, name, spaceId, spaceLabel, here} while Replace waits for an answer.
    property var templateConfirm: null
    readonly property var templateApplying: service ? service.templateApplying : null
    // The one line under the templates heading, if any (an apply in flight replaces the others).
    readonly property string templateState: {
        if (!templatesShown) return ""
        if (templateApplying) return "Applying “" + templateApplying.name + "” to " + templateApplying.label + "…"
        if (tplSpace) {
            const label = tplSpace.label || tplSpace.id
            if (tplSpace.live === true)
                return service.context && tplSpace.workspace === service.context.workspace ? ""
                    : label + " is open in Herdr away from this workspace. A template you pick applies to its card there."
            if (tplCode === "cards_off") return "Card mode is off. A template you pick applies when card mode is on and " + label + " is next shown."
            if (tplCode === "helper_unavailable") return "OmaRelay's desktop helper is not running. A template you pick applies when " + label + " is next shown."
            if (tplCode === "helper_timeout") return "OmaRelay's desktop helper is busy. A template you pick applies when it can."
            return ""
        }
        if (tplCode === "helper_too_old") return ""
        if (tplCode === "other_machine") return "The space in Herdr belongs to another machine. Change its card there."
        return /^[a-z_]{1,40}$/.test(tplCode) ? "Templates can't be applied right now (" + tplCode + ")." : "Templates can't be applied right now."
    }
    // Tags, faces and description, as Hyprflip's saved cards describe faces.
    function templateDetail(t) {
        const used = !!tplSpace && !!tplSpace.template && tplSpace.template.missing !== true && t.id === tplSpace.template.id
        const tags = ["Template"]
        if (used) tags.push("In use")
        if (used && tplSpace.template.edited === true) tags.push("Changed since")
        tags.push(t.builtin ? (t.edited ? "Built-in, edited" : "Built-in") : "Yours")
        if (t.default === true) tags.push("New spaces")
        const faces = t.kind === "none" ? "Herdr alone, no card" : t.faces.map(f => f.join(" + ")).join(" ↔ ")
        return [tags.join(" · "), faces].concat(typeof t.description === "string" && t.description ? [t.description] : []).join("\n")
    }
    // Replacing a space's card has no undo, so it asks once, with Keep card focused.
    function askTemplate(t) {
        if (!service || templateApplying || !tplSpace || !t) return
        templateConfirm = {id: t.id, token: t.token, name: t.name, spaceId: tplSpace.id, spaceLabel: tplSpace.label || tplSpace.id,
                           here: tplSpace.live === true && tplSpace.workspace !== null && !!service.context && tplSpace.workspace === service.context.workspace}
        Qt.callLater(() => keepTemplate.forceActiveFocus())
    }
    function libraryRow(index) {
        return index < savedRows.length ? savedRepeater.itemAt(index) : templateRepeater.itemAt(index - savedRows.length)
    }
    readonly property bool hasFrontApp: !!(service && service.context && service.context.anchor)
    readonly property string frontAppName: {
        if (!hasFrontApp) return ""
        const lbl = service.context.anchor_label || "Selected app"
        const ttl = service.context.anchor_title || ""
        if (ttl && ttl !== lbl) return ttl.startsWith(lbl) ? ttl : (lbl + " · " + ttl)
        return lbl
    }
    function paneSummaryLabel(pane, c) {
        if (!pane) return ""
        const lbl = pane.label || ""
        const ttl = pane.title || ""
        if (!ttl || ttl === lbl) return lbl
        let dup = false
        if (c && Array.isArray(c.faces)) {
            let count = 0
            for (const f of c.faces)
                for (const p of (f.panes || []))
                    if (p.label === lbl) count++
            dup = count > 1
        }
        if (dup || lbl === "Herdr") return ttl
        return lbl
    }
    readonly property string progressTitle: !service ? ""
        : service.installing ? "Installing Hyprflip…"
        : service.cancelled ? "Cancelling…"
        : service.opening ? "Opening “" + service.opening.name + "”…"
        : actionTitle(service.operation)
    implicitWidth: root.theme.space(440)
    implicitHeight: Math.min(column.implicitHeight, root.theme.space(660))

    function actionTitle(operation) {
        const titles = {create: "Creating your card…", open: "Opening your saved card…", manage: "Updating saved cards…",
                        edit: "Editing your card…", preview: "Previewing the transition…", flip: "Flipping your card…"}
        if (operation && operation.action === "face") return "Showing " + faceName(operation.face) + "…"
        return (operation && titles[operation.action]) || "Working on your card…"
    }
    function focusEntry() {
        if (recordingShortcut) return
        if (question && question.mode === "input") { nameInput.forceActiveFocus(); return }
        if (question) {
            const row = choiceRepeater.count > 0 ? choiceRepeater.itemAt(Math.max(0, Math.min(choiceCursor, choiceRepeater.count - 1))) : null
            ;(row || choices).forceActiveFocus()
            return
        }
        // Back from an edit that closed the panel: return to the control used.
        if (service && service.resumed && restoreFocus()) return
        if (page === "cards" && pageVisible && search.visible) search.forceActiveFocus()
        else if (page === "cards" && pageVisible && chooseBack.visible && chooseBack.enabled) chooseBack.forceActiveFocus()
        else { placingFocus = true; keys.forceActiveFocus(); placingFocus = false }
    }
    function back() {
        if (question) service.cancel()
        else if (templateConfirm) { templateConfirm = null; search.forceActiveFocus() }
        else if (confirmUngroup) { ungroupKey = ""; ungroupButton.forceActiveFocus() }
        else if (page === "motion" || page === "shortcuts") { service.page = "settings"; focusEntry() }
        else if (page !== "cards") { service.page = "cards"; paneAddress = ""; focusEntry() }
        else closeRequested()
    }
    // Arranging a face keeps its selected app; anything that moves, swaps or
    // removes an app, or leaves the card, starts again without one.
    function edit(intent, face, pane) {
        if (["previous", "next", "horizontal", "vertical", "balance", ""].indexOf(intent) < 0) paneAddress = ""
        service.edit(intent, face, pane)
    }
    // An app on a hidden face: show that face and keep the app selected. An
    // empty edit intent would open Hyprflip's whole edit chooser instead.
    // Helpers with the face action (capabilities.show_face) reach any face;
    // with older ones a two-face card flips, and a third or fourth face waits
    // for "Show and edit".
    function choosePane(faceIndex, address, showing) {
        paneCardKey = card.key
        if (showing) paneAddress = paneAddress === address ? "" : address
        else if (canShowFace) { paneAddress = address; service.cardAction("face", {face: faceIndex, pane: address}, true) }
        else if (!manyFaces) { paneAddress = address; service.cardAction("flip", {}, true) }
    }
    function selectedPane() {
        if (!card || !paneAddress) return null
        for (const face of card.faces) {
            const index = face.panes.findIndex(p => p.address === paneAddress)
            if (index >= 0) return {face: face, index: index, showing: card.active === face.index || card.unfolded}
        }
        return null
    }
    function reorderPane(dy) {
        const found = selectedPane()
        if (!found || !found.showing) return
        const target = found.index + dy
        if (target >= 0 && target < found.face.panes.length) edit(dy < 0 ? "previous" : "next", found.face.index, paneAddress)
    }
    function removePane() {
        const found = selectedPane()
        const focused = root.Window.activeFocusItem
        if (!found || !found.showing || !focused || focused.paneAddress !== paneAddress) return
        if (found.face.panes.length > 1 || manyFaces) edit("remove", found.face.index, paneAddress)
    }
    // The helper names faces (Front, Back, Face 3, Face 4); older helpers only send two.
    function faceName(index) {
        const face = card && card.faces ? card.faces[index] : null
        return face && face.name ? face.name : index === 0 ? "Front" : index === 1 ? "Back" : "Face " + (index + 1)
    }
    function nextFace(index) { return card && card.faces && card.faces.length ? (index + 1) % card.faces.length : 0 }
    readonly property bool manyFaces: !!card && card.faces.length > 2
    // The program that manages the card (Hyprflip 0.3.0-rc.27 card_owner), such as OmaRelay, or "".
    readonly property string owner: !!card && typeof card.owner === "string" ? card.owner : ""
    // What a managing program does with the panel's edits, as it has said. Another program gets "Managed by" alone,
    // and a word on Ungroup that promises nothing.
    readonly property var ownerNotes: ({
        "OmaRelay": {
            edit: "It keeps your changes as its card.",
            ungroup: "OmaRelay builds this card again on the next visit to its space.",
            remove: "OmaRelay saves the card without this app; it won't come back.",
            fullscreen: "OmaRelay won't switch this card while it's fullscreen."
        }
    })
    function ownerNote(kind) {
        const notes = ownerNotes[owner]
        if (notes) return notes[kind] || ""
        return owner && kind === "ungroup" ? owner + " may build this card again." : ""
    }
    // A covered card shows the window over it (Herdr, say), not its own face.
    function faceShown(index) { return !!card && (card.unfolded || (card.active === index && !card.covered)) }
    readonly property bool canShowFace: !!caps.show_face
    function groupName(header, options, value) {
        const option = options.find(o => String(o.value) === String(value))
        return header + ", " + (option ? option.label + " selected" : "none selected")
    }

    // Keyboard movement walks the controls on the page in reading order;
    // arrows move by row and column, Tab by control.
    function focusables() {
        const found = []
        function walk(item) {
            if (!item || !item.visible) return
            if (item.activeFocusOnTab && item.enabled) found.push(item)
            for (const child of item.children) walk(child)
        }
        walk(column)
        return found
    }
    function focusKey(item) {
        for (const name of ["accessibleName", "title", "label", "text", "objectName"])
            if (item[name] !== undefined && item[name] !== "") return name + ":" + item[name]
        return ""
    }
    function noteFocus(item) {
        const index = focusables().indexOf(item)
        if (index >= 0) { lastFocus = {page: page, key: focusKey(item), index: index}; focusLost = false }
        else if (!placingFocus) focusLost = true
    }
    function restoreFocus() {
        const saved = lastFocus
        if (!saved || saved.page !== page || !pageVisible) return false
        const list = focusables()
        if (!list.length) return false
        const match = list.find(i => saved.key && focusKey(i) === saved.key) || list[Math.min(saved.index, list.length - 1)]
        match.forceActiveFocus(Qt.OtherFocusReason)
        return true
    }
    // The rows were rebuilt, or the progress view gave the page back: if focus
    // fell out of the page, put it back where it was.
    function recoverFocus() {
        const window = root.Window.window
        if (!focusLost || !window || !window.visible || !pageVisible || typing) return
        if (!restoreFocus()) focusEntry()
    }
    function moveFocus(dx, dy) {
        const list = focusables()
        if (!list.length) return
        gate.reset()
        const current = root.Window.activeFocusItem
        if (list.indexOf(current) < 0) {
            (dy < 0 || dx < 0 ? list[list.length - 1] : list[0]).forceActiveFocus(Qt.TabFocusReason)
            return
        }
        const box = item => {
            const p = item.mapToItem(column, 0, 0)
            return {item: item, x: p.x, y: p.y, w: item.width, h: item.height, cx: p.x + item.width / 2, cy: p.y + item.height / 2}
        }
        const here = box(current)
        const others = list.filter(i => i !== current).map(box)
        let target = null
        if (dy !== 0) {
            const ahead = others.filter(b => dy > 0 ? b.y >= here.cy - 1 && b.cy > here.cy + 1 : b.y + b.h <= here.cy + 1 && b.cy < here.cy - 1)
            if (!ahead.length) return
            const nearest = ahead.reduce((a, b) => Math.abs(b.cy - here.cy) < Math.abs(a.cy - here.cy) ? b : a)
            const row = ahead.filter(b => b.y < nearest.y + nearest.h && b.y + b.h > nearest.y)
            const score = b => Math.max(0, b.x - (here.x + here.w), here.x - (b.x + b.w)) * 10000 + Math.abs(b.x - here.x)
            target = row.reduce((a, b) => score(b) < score(a) ? b : a)
        } else {
            const beside = others.filter(b => b.y < here.cy && b.y + b.h > here.cy && (dx > 0 ? b.cx > here.cx : b.cx < here.cx))
            if (!beside.length) return
            target = beside.reduce((a, b) => Math.abs(b.cx - here.cx) < Math.abs(a.cx - here.cx) ? b : a)
        }
        target.item.forceActiveFocus(Qt.TabFocusReason)
    }
    function moveTab(direction) {
        const list = focusables()
        if (!list.length) return
        gate.reset()
        const from = list.indexOf(root.Window.activeFocusItem)
        const next = from < 0 ? (direction > 0 ? 0 : list.length - 1) : (from + direction + list.length) % list.length
        list[next].forceActiveFocus(direction > 0 ? Qt.TabFocusReason : Qt.BacktabFocusReason)
    }
    function showItem(item) {
        if (!item) return
        let ancestor = item
        while (ancestor && ancestor !== column) ancestor = ancestor.parent
        if (!ancestor) return
        const maxY = Math.max(0, scroller.contentHeight - scroller.height)
        const y = item.mapToItem(column, 0, 0).y
        if (y < scroller.contentY) scroller.contentY = Math.max(0, Math.min(maxY, y))
        else if (y + item.height > scroller.contentY + scroller.height) scroller.contentY = Math.max(0, Math.min(maxY, y + item.height - scroller.height))
    }
    onChoiceCursorChanged: showItem(choiceRepeater.itemAt(choiceCursor))
    onCursorChanged: showItem(libraryRow(cursor))
    onLibraryRowsChanged: if (libraryRows && (cursor < 0 || cursor >= libraryRows.length)) cursor = Math.max(0, libraryRows.length - 1)
    onDurationMsChanged: if (!duration.activeFocus) duration.text = String(durationMs === undefined ? 420 : durationMs)
    onAdvancedChanged: if (advanced) duration.text = String(durationMs === undefined ? 420 : durationMs)
    // A new answer (a reopen, or an apply that ended) ends a confirmation it was not given for. An answer that brings
    // the search field takes focus only from the key catcher, never from a control the person moved to.
    onTplAnswerChanged: {
        if (templateConfirm) {
            const inConfirm = !!root.Window.activeFocusItem && [keepTemplate, replaceTemplate].indexOf(root.Window.activeFocusItem) >= 0
            templateConfirm = null
            if (inConfirm) Qt.callLater(() => search.visible ? search.forceActiveFocus() : root.focusEntry())
        }
        if (libraryRows && (cursor < 0 || cursor >= libraryRows.length)) cursor = Math.max(0, libraryRows.length - 1)
        Qt.callLater(() => { if (root.Window.activeFocusItem === keys && search.visible && root.page === "cards" && root.pageVisible) root.focusEntry() })
    }
    onConfirmUngroupChanged: if (confirmUngroup) Qt.callLater(() => keepCard.forceActiveFocus())
    Keys.onEscapePressed: back()
    // While someone types or records a shortcut, the pointer never takes focus.
    PointerMoveGate {
        id: gate
        referenceItem: root
        property bool paused: root.typing
    }
    Connections {
        target: root.Window.window
        function onActiveFocusItemChanged() {
            const item = root.Window.window.activeFocusItem
            root.showItem(item)
            root.noteFocus(item)
        }
    }
    Connections {
        target: root.service
        function onFreshOpen() { root.filter = ""; root.cursor = 0; root.ungroupKey = ""; root.templateConfirm = null }
        function onQuestionChanged() {
            root.choiceCursor = 0
            nameInput.text = ""
            scroller.contentY = 0
            Qt.callLater(root.focusEntry)
        }
        function onPageChanged() { root.ungroupKey = ""; root.templateConfirm = null; scroller.contentY = 0; Qt.callLater(root.focusEntry) }
        function onSnapshotChanged() { Qt.callLater(root.recoverFocus) }
        function onBusyChanged() { Qt.callLater(root.recoverFocus) }
        function onCurrentCardChanged() {
            if (!root.card || root.card.key !== root.paneCardKey || !root.card.faces.some(f => f.panes.some(p => p.address === root.paneAddress))) root.paneAddress = ""
        }
    }

    PanelKeyCatcher {
        id: keys
        anchors.fill: parent
        blocked: root.recordingShortcut
        reorderable: root.page === "edit" && root.paneAddress !== ""
        onMoveRequested: function(dx, dy) { root.moveFocus(dx, dy) }
        onTabRequested: function(direction) { root.moveTab(direction) }
        onReorderRequested: function(dy) { root.reorderPane(dy) }
        onDeleteRequested: root.removePane()
        onCloseRequested: root.back()

        Flickable {
            id: scroller
            anchors.fill: parent
            contentHeight: column.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            Controls.ScrollBar.vertical: Controls.ScrollBar { policy: scroller.contentHeight > scroller.height ? Controls.ScrollBar.AsNeeded : Controls.ScrollBar.AlwaysOff }
            ColumnLayout {
                id: column
                width: scroller.width
                spacing: root.theme.space(12)

                RowLayout {
                    Layout.fillWidth: true
                    spacing: root.theme.space(6)
                    Label {
                        theme: root.theme
                        text: root.question ? "Choose for your card" : (root.page === "settings" ? "Settings" : root.page === "shortcuts" ? "Keyboard shortcuts" : root.page === "motion" ? "Motion" : root.page === "edit" ? "Edit card" : "Cards")
                        font.pixelSize: root.theme.fontHeading
                        font.bold: true
                        Layout.fillWidth: true
                    }
                    Label { theme: root.theme; text: "Saving…"; visible: root.quietBusy; font.pixelSize: root.theme.fontBodySmall }
                    Action { theme: root.theme; kit: root.kit; text: "Back"; visible: root.pageVisible && root.page !== "cards"; onClicked: root.back() }
                    Action { theme: root.theme; kit: root.kit; text: "Settings"; visible: root.pageVisible && root.page === "cards" && root.snapshotData.available; onClicked: root.service.page = "settings" }
                    Action { theme: root.theme; kit: root.kit; text: "Close"; onClicked: root.closeRequested() }
                }
                // Errors name the app and the sizes involved; show all of it.
                Notice {
                    theme: root.theme
                    kit: root.kit
                    Layout.fillWidth: true
                    text: root.service ? root.service.notice : "Starting " + root.appName + "…"
                    error: !!root.service && root.service.failed
                }
                ColumnLayout {
                    visible: root.showProgress
                    Layout.fillWidth: true
                    spacing: root.theme.space(6)
                    Label { theme: root.theme; text: root.progressTitle; Layout.fillWidth: true; font.bold: true }
                    Label { theme: root.theme; text: root.service && root.service.opening ? "Waiting for " + root.service.opening.labels.join(", ") : ""; visible: text.length > 0; Layout.fillWidth: true }
                    Label {
                        theme: root.theme
                        Layout.fillWidth: true
                        text: !root.service ? "" : root.service.installing ? root.service.installingHintText
                            : root.service.opening ? "Apps that have opened stay open if you cancel." : ""
                        visible: text.length > 0
                    }
                    // Only card operations can be cancelled; an install runs to the end.
                    Action { theme: root.theme; kit: root.kit; text: "Cancel"; visible: !!root.service && !root.service.installing; enabled: !!root.service && !root.service.cancelled; onClicked: root.service.cancel() }
                }
                // Installer progress: one row per step. A failed install keeps its
                // steps for the fix; a finished one says so in the notice instead.
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: root.theme.space(6)
                    visible: !!root.service && root.service.installSteps.length > 0 && (root.service.installing || !root.service.installOk)
                    Repeater {
                        model: root.service ? root.service.installSteps : []
                        delegate: RowLayout {
                            required property var modelData
                            Layout.fillWidth: true
                            spacing: root.theme.space(8)
                            Label {
                                theme: root.theme
                                Layout.alignment: Qt.AlignTop
                                text: modelData.status === "ok" ? "✓" : modelData.status === "failed" ? "✗" : "…"
                                color: modelData.status === "failed" ? root.theme.urgent : modelData.status === "ok" ? root.theme.accent : root.theme.popupText
                                font.bold: true
                                Accessible.name: modelData.status === "ok" ? "Done" : modelData.status === "failed" ? "Failed" : "In progress"
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: root.theme.space(2)
                                Label { theme: root.theme; Layout.fillWidth: true; text: modelData.title; wrapMode: Text.WordWrap; font.bold: modelData.status !== "ok" }
                                Label {
                                    theme: root.theme
                                    Layout.fillWidth: true
                                    visible: !!modelData.detail
                                    text: modelData.detail || ""
                                    wrapMode: Text.WrapAnywhere
                                    font.pixelSize: root.theme.fontBodySmall
                                }
                                TextEdit {
                                    Layout.fillWidth: true
                                    visible: !!modelData.fix
                                    text: modelData.fix || ""
                                    readOnly: true
                                    selectByMouse: true
                                    selectByKeyboard: true
                                    activeFocusOnTab: true
                                    wrapMode: TextEdit.WrapAnywhere
                                    color: root.theme.popupText
                                    font.family: root.theme.fontFamily
                                    font.pixelSize: root.theme.fontBodySmall
                                    Accessible.role: Accessible.EditableText
                                    Accessible.readOnly: true
                                    Accessible.name: "Command to run: " + text
                                    // Selected while focused, so Ctrl+C copies it and focus is visible.
                                    onActiveFocusChanged: activeFocus ? selectAll() : deselect()
                                }
                            }
                        }
                    }
                }
                // The bootstrap stopped on missing build packages; install them in a terminal.
                RowLayout {
                    Layout.fillWidth: true
                    spacing: root.theme.space(8)
                    visible: !root.busy && !!root.service && root.service.canInstallPackages && root.service.missingPackages.length > 0
                    Label {
                        theme: root.theme
                        Layout.fillWidth: true
                        text: root.service && root.service.awaitingPackages
                            ? "Enter your password in the terminal. Hyprflip installs once " + root.service.missingPackages.join(", ") + " are in."
                            : "Hyprflip needs " + (root.service ? root.service.missingPackages.join(", ") : "") + " to build."
                        wrapMode: Text.WordWrap
                    }
                    Action {
                        theme: root.theme
                        kit: root.kit
                        objectName: "installPackages"
                        text: root.service && root.service.awaitingPackages ? "Open terminal again" : "Install build tools"
                        onClicked: root.service.installPackages()
                    }
                }
                RowLayout {
                    visible: !root.busy && !root.snapshotData.available && !!root.service && root.service.hyprflipState !== "ready"
                    Action {
                        theme: root.theme
                        kit: root.kit
                        objectName: "installHyprflip"
                        text: !root.service ? "" : root.service.hyprflipState === "outdated" ? "Update Hyprflip"
                            : root.service.hyprflipState === "unloaded" ? "Reinstall Hyprflip" : "Install Hyprflip"
                        enabled: !!root.service && !root.service.refreshing
                        onClicked: root.service.installHyprflip()
                    }
                }
                // Cards still work, but this panel is paired with a different Hyprflip.
                RowLayout {
                    Layout.fillWidth: true
                    spacing: root.theme.space(8)
                    visible: !root.busy && !!root.snapshotData.available && !!root.service && root.service.hyprflipState === "outdated" && !root.service.failed && root.page === "cards"
                    Label { theme: root.theme; Layout.fillWidth: true; text: "A newer Hyprflip is paired with this " + root.appName + "."; wrapMode: Text.WordWrap }
                    Action { theme: root.theme; kit: root.kit; text: "Update Hyprflip"; onClicked: root.service.installHyprflip() }
                }
                // Asked once on an install that predates the movement shortcuts:
                // either answer is recorded by Hyprflip, and Settings changes it later.
                ColumnLayout {
                    objectName: "navigationOffer"
                    Layout.fillWidth: true
                    spacing: root.theme.space(6)
                    visible: !root.busy && !!root.snapshotData.available && !!root.service && root.service.hyprflipState === "ready" && !root.service.failed
                             && root.page === "cards" && root.question === null && root.caps.navigation === true
                             && root.snapshotData.navigation === "off" && !root.snapshotData.navigation_choice
                    Label { theme: root.theme; Layout.fillWidth: true; text: "Move whole cards with " + root.desktopName + "’s keys?"; font.bold: true; wrapMode: Text.WordWrap }
                    Label {
                        theme: root.theme
                        Layout.fillWidth: true
                        text: "Super+Shift+arrows and Super+Shift+1…0 would move every app in a card together. Windows in no card move as before. You can change this in Settings."
                        wrapMode: Text.WordWrap
                        font.pixelSize: root.theme.fontBodySmall
                    }
                    RowLayout {
                        spacing: root.theme.space(6)
                        Action { theme: root.theme; kit: root.kit; text: "Turn on"; onClicked: root.service.run("navigation", {enabled: true}) }
                        Action { theme: root.theme; kit: root.kit; text: "No thanks"; tooltipText: "Keep " + root.desktopName + "’s keys as they are"; onClicked: root.service.run("navigation", {enabled: false}) }
                    }
                }

                // Every backend question is displayed here, keeping a single UI flow.
                ColumnLayout {
                    Layout.fillWidth: true
                    visible: root.question !== null
                    Label { theme: root.theme; Layout.fillWidth: true; text: root.question ? root.question.prompt : ""; font.bold: true }
                    KeyField {
                        theme: root.theme
                        kit: root.kit
                        id: nameInput
                        Layout.fillWidth: true
                        visible: root.question !== null && root.question.mode === "input"
                        placeholderText: root.question ? root.question.prompt : ""
                        maximumLength: 64
                        onAccepted: if (text.trim()) root.service.reply(text.trim())
                        Accessible.name: root.question ? root.question.prompt : "Card name"
                    }
                    FocusScope {
                        id: choices
                        Layout.fillWidth: true
                        implicitHeight: choiceList.implicitHeight
                        visible: root.question !== null && root.question.mode === "select"
                        Keys.onUpPressed: { root.choiceCursor = Math.max(0, root.choiceCursor - 1); const row = choiceRepeater.itemAt(root.choiceCursor); if (row) row.forceActiveFocus() }
                        Keys.onDownPressed: { root.choiceCursor = Math.max(0, Math.min(choiceRepeater.count - 1, root.choiceCursor + 1)); const row = choiceRepeater.itemAt(root.choiceCursor); if (row) row.forceActiveFocus() }
                        Keys.onReturnPressed: if (root.question && root.question.choices[root.choiceCursor]) root.service.reply(root.question.choices[root.choiceCursor].value)
                        Keys.onEnterPressed: if (root.question && root.question.choices[root.choiceCursor]) root.service.reply(root.question.choices[root.choiceCursor].value)
                        Column {
                            id: choiceList
                            width: parent.width
                            Repeater {
                                id: choiceRepeater
                                model: root.question ? root.question.choices : []
                                ChoiceRow {
                                    theme: root.theme
                                    kit: root.kit
                                    required property var modelData
                                    required property int index
                                    width: choiceList.width
                                    title: modelData.label
                                    detail: [modelData.title && modelData.title !== modelData.label ? modelData.title : "", modelData.detail || ""].filter(Boolean).join(" · ")
                                    selected: choices.activeFocus && root.choiceCursor === index
                                    pointerGate: gate
                                    onActiveFocusChanged: if (activeFocus) root.choiceCursor = index
                                    onActivated: root.service.reply(modelData.value)
                                }
                            }
                        }
                    }
                    RowLayout {
                        Action { theme: root.theme; kit: root.kit; text: "Continue"; visible: nameInput.visible; enabled: nameInput.text.trim().length > 0; onClicked: root.service.reply(nameInput.text.trim()) }
                        Action { theme: root.theme; kit: root.kit; text: "Cancel"; onClicked: root.service.cancel() }
                    }
                }

                ColumnLayout {
                    visible: root.pageVisible && !!root.snapshotData.available && root.page === "cards"
                    Layout.fillWidth: true
                    spacing: root.theme.space(10)
                    ColumnLayout {
                        visible: !!root.service && (root.service.cardsHere.length > 1 || (!root.card && root.service.cardsHere.length > 0))
                        Layout.fillWidth: true
                        Label { theme: root.theme; text: "Open cards on this workspace"; font.pixelSize: root.theme.fontBodySmall }
                        Repeater {
                            model: root.service ? root.service.cardsHere : []
                            ChoiceRow {
                                theme: root.theme
                                kit: root.kit
                                required property var modelData
                                Layout.fillWidth: true
                                title: modelData.name
                                detail: (typeof modelData.owner === "string" && modelData.owner ? "Managed by " + modelData.owner + " · " : "") + "Select to flip or edit"
                                checkable: true
                                selected: !!root.card && modelData.key === root.card.key
                                pointerGate: gate
                                onActivated: root.service.selectedKey = modelData.key
                            }
                        }
                    }
                    ColumnLayout {
                        visible: root.card !== null
                        Layout.fillWidth: true
                        spacing: root.theme.space(8)
                        Label { theme: root.theme; text: root.card ? root.card.name : ""; Layout.fillWidth: true; font.bold: true; font.pixelSize: root.theme.fontTitle }
                        Label { theme: root.theme; objectName: "cardDetail"; text: root.card ? "Workspace " + root.card.workspace_label + (root.card.unfolded ? (root.manyFaces ? " · All faces visible" : " · Both sides visible") : "") + (root.card.floating ? " · Floating" : "") + (root.card.fullscreen ? " · Fullscreen" : "") + (root.owner ? " · Managed by " + root.owner : "") : ""; Layout.fillWidth: true; wrapMode: Text.WordWrap; font.pixelSize: root.theme.fontBodySmall }
                        Repeater {
                            model: root.card ? root.card.faces : []
                            RowLayout {
                                required property var modelData
                                Layout.fillWidth: true
                                spacing: root.theme.space(6)
                                Label { theme: root.theme; text: root.faceName(modelData.index); Layout.minimumWidth: root.theme.space(48); Layout.maximumWidth: root.theme.space(120); font.bold: !!root.card && root.card.active === modelData.index && !root.card.covered }
                                Label { theme: root.theme; text: modelData.panes.map(p => root.paneSummaryLabel(p, root.card)).join(" · "); Layout.fillWidth: true }
                                Label { theme: root.theme; text: "Showing"; visible: root.faceShown(modelData.index); color: root.theme.accent; font.pixelSize: root.theme.fontBodySmall }
                            }
                        }
                        Flow {
                            Layout.fillWidth: true
                            spacing: root.theme.space(6)
                            Action {
                                theme: root.theme
                                kit: root.kit
                                text: "Flip"
                                enabled: !!root.card && !root.card.unfolded
                                tooltipText: !root.card ? "" : root.card.unfolded ? "Fold the card first" : root.card.faces.length > 2 ? "Turn to " + root.faceName(root.nextFace(root.card.active)) : ""
                                onClicked: root.service.cardAction("flip")
                            }
                            // A card left with one face of its own (under a cover) would only set the cover beside it.
                            Action {
                                theme: root.theme
                                kit: root.kit
                                text: root.card && root.card.unfolded ? "Fold" : "Unfold"
                                visible: !!root.card && root.card.kind === "container"
                                enabled: !(root.card && !root.card.unfolded && root.card.faces.length < 2)
                                tooltipText: root.card && !root.card.unfolded && root.card.faces.length < 2 ? "This card has one face of its own" : ""
                                onClicked: root.service.cardAction("unfold")
                            }
                            Action { theme: root.theme; kit: root.kit; text: root.card && root.card.floating ? "Tile card" : "Float card"; visible: !!root.caps.floating; enabled: !(root.card && root.card.fullscreen); tooltipText: root.card && root.card.fullscreen ? "Leave fullscreen first" : ""; onClicked: root.service.cardAction("floating") }
                            Action { theme: root.theme; kit: root.kit; text: root.card && root.card.fullscreen ? "Leave fullscreen" : "Fullscreen"; visible: !!root.caps.fullscreen && !!root.card && root.card.native === true; tooltipText: "Fill the screen with the whole card · Apps keep their toolbars" + (root.ownerNote("fullscreen") && !(root.card && root.card.fullscreen) ? " · " + root.ownerNote("fullscreen") : ""); onClicked: root.service.cardAction("fullscreen") }
                            Action { theme: root.theme; kit: root.kit; text: "Edit"; visible: !!root.card && root.card.kind === "container"; onClicked: root.service.page = "edit" }
                            Action { theme: root.theme; kit: root.kit; text: "Save…"; visible: !!root.card && root.card.kind === "container"; onClicked: root.edit("save", root.card.active, null) }
                        }
                        Label { theme: root.theme; text: "Ungroup this pair, then choose Create a new card to enable editing and saved arrangements."; visible: !!root.card && root.card.kind === "pair"; Layout.fillWidth: true }
                    }
                    PanelSeparator { theme: root.theme; Layout.fillWidth: true; visible: root.card !== null || (!!root.service && root.service.cardsHere.length > 0) }
                    ColumnLayout {
                        id: savedLibrary
                        Layout.fillWidth: true
                        spacing: root.theme.space(8)
                        visible: root.hasLibrary || root.card !== null || !!root.snapshotData.library_error || root.templatesShown
                        Label { theme: root.theme; text: "Saved cards"; font.bold: true }
                        Notice { theme: root.theme; kit: root.kit; Layout.fillWidth: true; text: root.snapshotData.library_error || ""; error: true }
                        KeyField {
                            theme: root.theme
                            kit: root.kit
                            id: search
                            objectName: "librarySearch"
                            Layout.fillWidth: true
                            visible: root.hasLibrary
                            placeholderText: root.templatesShown && !!root.tplSpace ? "Search saved cards and templates…" : "Search saved cards…"
                            Accessible.name: root.templatesShown && !!root.tplSpace ? "Search saved cards and templates" : "Search saved cards"
                            text: root.filter
                            onTextEdited: { root.filter = text; root.cursor = 0 }
                            Keys.onUpPressed: root.cursor = Math.max(0, root.cursor - 1)
                            // One cursor walks the saved cards, then the templates.
                            Keys.onDownPressed: root.cursor = Math.max(0, Math.min(root.libraryRows.length - 1, root.cursor + 1))
                            // Escape clears a search before it closes anything.
                            Keys.onEscapePressed: event => { if (text.length > 0) { root.filter = ""; root.cursor = 0 } else event.accepted = false }
                            onAccepted: {
                                const r = root.libraryRows[root.cursor]
                                if (!r) return
                                if (r.kind === "saved") root.service.savedAction("open", r.row)
                                else root.askTemplate(r.row)
                            }
                        }
                        ColumnLayout {
                            Layout.fillWidth: true
                            spacing: root.theme.space(2)
                            Repeater {
                                id: savedRepeater
                                model: root.savedRows
                                RowLayout {
                                    required property var modelData
                                    required property int index
                                    Layout.fillWidth: true
                                    spacing: root.theme.space(6)
                                    ChoiceRow {
                                        theme: root.theme
                                        kit: root.kit
                                        Layout.fillWidth: true
                                        title: modelData.name
                                        detail: [modelData.detail, modelData.description].filter(Boolean).join("\n")
                                        selected: search.activeFocus && root.cursor === index
                                        pointerGate: gate
                                        onPointed: if (search.activeFocus) root.cursor = index
                                        onActivated: root.service.savedAction("open", modelData)
                                    }
                                    Action { theme: root.theme; kit: root.kit; text: "Manage"; accessibleName: "Manage " + modelData.name; tooltipText: "Rename, duplicate or delete “" + modelData.name + "”"; onClicked: root.service.savedAction("manage", modelData) }
                                }
                            }
                        }
                        Label {
                            theme: root.theme
                            Layout.fillWidth: true
                            text: !root.filter ? "Save a card to reopen its apps and layout later."
                                : root.templatesShown && !!root.tplSpace ? "Nothing matches your search. Escape clears it."
                                : "No saved cards match your search. Escape clears it."
                            // A search that finds only templates says nothing here.
                            visible: root.savedRows.length === 0 && !root.snapshotData.library_error && !(root.filter && root.templateRows.length > 0)
                        }
                        // OmaRelay's templates: a search that matches none of them leaves the group out.
                        ColumnLayout {
                            objectName: "templateGroup"
                            Layout.fillWidth: true
                            Layout.topMargin: root.theme.space(6)
                            spacing: root.theme.space(8)
                            visible: root.templatesShown && !(root.filter && !!root.tplSpace && root.templateRows.length === 0 && !root.templateConfirm)
                            Label {
                                theme: root.theme
                                objectName: "templateHeading"
                                Layout.fillWidth: true
                                text: root.tplSpace ? "Templates for " + root.tplSpace.label : "Templates"
                                font.bold: true
                            }
                            Notice {
                                theme: root.theme
                                kit: root.kit
                                objectName: "templateNotice"
                                Layout.fillWidth: true
                                error: true
                                text: !root.tplSpace && root.tplCode === "helper_too_old" && !root.templateApplying && !root.templateConfirm
                                    ? "OmaRelay's desktop helper is older than OmaRelay. Restart it to apply templates." : ""
                            }
                            Label {
                                theme: root.theme
                                objectName: "templateState"
                                Layout.fillWidth: true
                                text: root.templateState
                                visible: text !== "" && !root.templateConfirm
                            }
                            Label {
                                theme: root.theme
                                objectName: "templateUnreadable"
                                Layout.fillWidth: true
                                text: "Your own templates could not be read. The built-in ones still work."
                                visible: !!root.tplSpace && root.tplAnswer.unreadable === true && !root.templateApplying && !root.templateConfirm
                            }
                            Label {
                                theme: root.theme
                                objectName: "templateMissing"
                                Layout.fillWidth: true
                                text: root.tplSpace ? root.tplSpace.label + "'s template was deleted. Its card builds from the built-in one." : ""
                                visible: !!root.tplSpace && !!root.tplSpace.template && root.tplSpace.template.missing === true && !root.templateApplying && !root.templateConfirm
                            }
                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: root.theme.space(2)
                                visible: !root.templateConfirm
                                Repeater {
                                    id: templateRepeater
                                    model: root.templateRows
                                    RowLayout {
                                        required property var modelData
                                        required property int index
                                        Layout.fillWidth: true
                                        spacing: root.theme.space(6)
                                        ChoiceRow {
                                            theme: root.theme
                                            kit: root.kit
                                            Layout.fillWidth: true
                                            title: modelData.name
                                            detail: root.templateDetail(modelData)
                                            enabled: !root.templateApplying
                                            Accessible.description: enabled ? "" : "OmaRelay is applying a template"
                                            selected: search.activeFocus && root.cursor === root.savedRows.length + index
                                            pointerGate: gate
                                            onPointed: if (search.activeFocus) root.cursor = root.savedRows.length + index
                                            onActivated: root.askTemplate(modelData)
                                        }
                                    }
                                }
                            }
                            Label {
                                theme: root.theme
                                Layout.fillWidth: true
                                text: "Edit templates in Inapse Spaces' settings: Spaces → Templates."
                                font.pixelSize: root.theme.fontBodySmall
                                visible: root.templateRows.length > 0 && !root.templateConfirm
                            }
                            // Replacing a space's card asks once, in place, as Ungroup does.
                            ColumnLayout {
                                objectName: "templateConfirm"
                                visible: !!root.templateConfirm
                                Layout.fillWidth: true
                                spacing: root.theme.space(6)
                                Label {
                                    theme: root.theme
                                    Layout.fillWidth: true
                                    font.bold: true
                                    text: !root.templateConfirm ? ""
                                        : root.templateConfirm.here ? "Replace this card with “" + root.templateConfirm.name + "”?"
                                        : "Replace " + root.templateConfirm.spaceLabel + "'s card with “" + root.templateConfirm.name + "”?"
                                }
                                Label { theme: root.theme; Layout.fillWidth: true; text: "Save it as a template first to keep it." }
                                Flow {
                                    Layout.fillWidth: true
                                    spacing: root.theme.space(6)
                                    Action {
                                        theme: root.theme
                                        kit: root.kit
                                        id: replaceTemplate
                                        text: "Replace"
                                        accessibleName: !root.templateConfirm ? "Replace"
                                            : root.templateConfirm.here ? "Replace this card with “" + root.templateConfirm.name + "”"
                                            : "Replace " + root.templateConfirm.spaceLabel + "'s card with “" + root.templateConfirm.name + "”"
                                        onClicked: { const c = root.templateConfirm; root.templateConfirm = null; root.service.applyTemplate(c) }
                                    }
                                    Action { theme: root.theme; kit: root.kit; id: keepTemplate; text: "Keep card"; onClicked: { root.templateConfirm = null; search.forceActiveFocus() } }
                                }
                            }
                        }
                    }
                    PanelSeparator { theme: root.theme; Layout.fillWidth: true; visible: root.card === null && savedLibrary.visible }
                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: root.theme.space(8)
                        visible: root.card === null
                        Label { theme: root.theme; text: "Create a new card"; font.bold: true; Layout.fillWidth: true }
                        Label {
                            theme: root.theme
                            text: "Front: " + root.frontAppName
                            visible: root.hasFrontApp && !!root.caps.containers
                            Layout.fillWidth: true
                        }
                        Label {
                            theme: root.theme
                            text: !root.caps.containers
                                ? "Update Hyprflip and its helper to create multi-app cards on dwindle."
                                : root.hasFrontApp
                                    ? "Choose another open app for the back. Apps are resized to fit the card automatically. Flip to switch sides."
                                    : "Select the app you want on the front, then reopen Cards to choose an app for the back."
                            Layout.fillWidth: true
                        }
                        Flow {
                            Layout.fillWidth: true
                            spacing: root.theme.space(6)
                            visible: !!root.caps.containers && (root.hasFrontApp || !!root.caps.picker)
                            Action {
                                theme: root.theme
                                kit: root.kit
                                id: chooseBack
                                text: "Choose app for back…"
                                visible: root.hasFrontApp && !!root.caps.containers
                                onClicked: root.service.run("create")
                            }
                            Action {
                                theme: root.theme
                                kit: root.kit
                                id: pickOnScreen
                                text: "Pick on screen…"
                                visible: !!root.caps.picker
                                tooltipText: "Click windows directly on screen to build a card (Shift+F7)"
                                onClicked: root.service.run("pick")
                            }
                        }
                        Label {
                            theme: root.theme
                            text: "For a different front, focus that app and reopen Cards."
                            visible: chooseBack.visible
                            Layout.fillWidth: true
                            font.pixelSize: root.theme.fontBodySmall
                        }
                    }
                    PanelSeparator { theme: root.theme; Layout.fillWidth: true }
                    Label {
                        theme: root.theme
                        text: (root.snapshotData.shortcuts && Array.isArray(root.snapshotData.shortcuts.rows) ? root.snapshotData.shortcuts.rows : []).filter(r => r.id === "edit" || r.id === "library").map(r => r.label + ": " + r.shortcut).join("\n")
                        visible: text.length > 0
                        Layout.fillWidth: true
                        font.pixelSize: root.theme.fontBodySmall
                    }
                }

                ColumnLayout {
                    visible: root.pageVisible && !!root.snapshotData.available && root.page === "settings"
                    Layout.fillWidth: true
                    spacing: root.theme.space(8)
                    // Hyprflip 0.3.0-rc.26 and later say whether what runs is what its install put in place: a core
                    // loaded from another build, or a helper copied over by hand. Reinstalling puts back the paired release.
                    ColumnLayout {
                        id: installDrift
                        objectName: "installDrift"
                        readonly property var check: root.snapshotData.install_check || null
                        readonly property var changed: check && check.changed ? check.changed : []
                        readonly property bool otherCore: !!check && check.loaded === "differs"
                        visible: !!check && (otherCore || changed.length > 0)
                        Layout.fillWidth: true
                        spacing: root.theme.space(4)
                        Label { theme: root.theme; text: "Hyprflip changed since it was installed"; font.bold: true; Layout.fillWidth: true; wrapMode: Text.WordWrap }
                        Label {
                            theme: root.theme
                            objectName: "installDriftDetail"
                            text: [installDrift.otherCore ? "The running core is not the installed one" : "",
                                   installDrift.changed.length ? "Changed: " + installDrift.changed.join(", ") : ""].filter(s => s).join(" · ")
                            font.pixelSize: root.theme.fontBodySmall
                            Layout.fillWidth: true
                            wrapMode: Text.WordWrap
                        }
                        Action {
                            theme: root.theme
                            kit: root.kit
                            objectName: "reinstallHyprflip"
                            text: "Reinstall Hyprflip"
                            accessibleName: "Reinstall Hyprflip to put back the release " + root.appName + " is paired with"
                            enabled: !!root.service && !root.service.refreshing
                            onClicked: root.service.installHyprflip()
                        }
                        PanelSeparator { theme: root.theme; Layout.fillWidth: true; Layout.topMargin: root.theme.space(4) }
                    }
                    Label { theme: root.theme; text: "Preferences apply to all cards and are kept after a restart."; Layout.fillWidth: true }
                    ChoiceRow {
                        theme: root.theme
                        kit: root.kit
                        Layout.fillWidth: true
                        title: "Motion"
                        detail: "Transition, speed and preview · Instant turns off motion"
                        pointerGate: gate
                        onActivated: root.service.page = "motion"
                    }
                    ChoiceRow {
                        theme: root.theme
                        kit: root.kit
                        Layout.fillWidth: true
                        title: "Keyboard shortcuts"
                        detail: "Change a shortcut or restore its default"
                        pointerGate: gate
                        onActivated: root.service.page = "shortcuts"
                    }
                    PanelSeparator { theme: root.theme; Layout.fillWidth: true; Layout.topMargin: root.theme.space(4); visible: root.caps.spacing === true || root.caps.divider === true }

                    SectionHeader { theme: root.theme; text: "App spacing"; visible: root.caps.spacing === true; foreground: root.theme.popupText; Layout.fillWidth: true }
                    OptionGroup {
                        theme: root.theme
                        kit: root.kit
                        id: spacingGroup
                        readonly property string accessibleName: root.groupName("App spacing", options, value)
                        visible: root.caps.spacing === true
                        options: [
                            {value: -1, label: "Desktop", detail: "Card apps keep the gaps between ordinary tiled windows."},
                            {value: 12, label: "Compact", detail: "12 px between card apps. Desktop gaps stay unchanged."}
                        ]
                        value: String(root.snapshotData.card_gap)
                        Accessible.role: Accessible.Grouping
                        Accessible.name: accessibleName
                        Accessible.description: "Left and right choose, Enter applies"
                        onChanged: value => { if (value !== spacingGroup.value) root.service.run("spacing", {gap: Number(value)}) }
                    }
                    Label {
                        theme: root.theme
                        text: (spacingGroup.options.find(o => String(o.value) === spacingGroup.value) || {detail: ""}).detail
                        visible: spacingGroup.visible && text.length > 0
                        Layout.fillWidth: true
                        font.pixelSize: root.theme.fontBodySmall
                    }

                    SectionHeader { theme: root.theme; text: "Fullscreen divider"; visible: root.caps.divider === true; foreground: root.theme.popupText; Layout.fillWidth: true; Layout.topMargin: root.theme.space(4) }
                    OptionGroup {
                        theme: root.theme
                        kit: root.kit
                        id: dividerGroup
                        readonly property string accessibleName: root.groupName("Fullscreen divider", options, value)
                        visible: root.caps.divider === true
                        options: [{value: 0, label: "Off"}, {value: 1, label: "1 px"}, {value: 2, label: "2 px"}, {value: 3, label: "3 px"}, {value: 4, label: "4 px"}]
                        value: String(root.snapshotData.fullscreen_divider)
                        Accessible.role: Accessible.Grouping
                        Accessible.name: accessibleName
                        Accessible.description: "Left and right choose, Enter applies"
                        onChanged: value => { if (value !== dividerGroup.value) root.service.run("divider", {width: Number(value)}) }
                    }
                    Label {
                        theme: root.theme
                        visible: dividerGroup.visible
                        text: "The line between the apps of a fullscreen card, in " +
                              (root.snapshotData.divider_color ? root.snapshotData.divider_color : "your accent color") + ". Off lets the apps touch."
                        Layout.fillWidth: true
                        font.pixelSize: root.theme.fontBodySmall
                    }

                    PanelSeparator { theme: root.theme; Layout.fillWidth: true; Layout.topMargin: root.theme.space(4); visible: accentToggle.visible || nearbyToggle.visible || navigationToggle.visible }
                    ToggleRow {
                        theme: root.theme
                        kit: root.kit
                        id: accentToggle
                        Layout.fillWidth: true
                        visible: root.caps.accent === true
                        label: "Accent ring"
                        description: "A ring in your theme’s accent color around every card · Follows theme changes"
                        checked: root.snapshotData.accent_ring === true
                        onClicked: root.service.run("accent", {enabled: !checked, color: root.service.accentHex})
                    }
                    ToggleRow {
                        theme: root.theme
                        kit: root.kit
                        id: nearbyToggle
                        Layout.fillWidth: true
                        visible: root.caps.nearby === true
                        label: "Card keys beside a card"
                        description: "From a window in no card, such as a terminal, flip, faces, unfold and peek act on the one card on that workspace"
                        // On unless Hyprflip says otherwise; it is the core's default.
                        checked: root.snapshotData.nearby_card !== false
                        onClicked: root.service.run("nearby", {enabled: !checked})
                    }
                    ToggleRow {
                        theme: root.theme
                        kit: root.kit
                        id: navigationToggle
                        objectName: "navigationToggle"
                        Layout.fillWidth: true
                        visible: root.caps.navigation === true
                        label: "Move whole cards with " + root.desktopName + "’s keys"
                        description: "Super+Shift+arrows and Super+Shift+1…0 move every app in a card together · Windows in no card move as before"
                            + (root.snapshotData.navigation === "edited" ? " · You changed these shortcuts; turning them off keeps your copy in a backup" : "")
                        checked: root.snapshotData.navigation === "on" || root.snapshotData.navigation === "edited"
                        onClicked: root.service.run("navigation", {enabled: !checked})
                    }
                    Label {
                        theme: root.theme
                        visible: root.caps.drag_to_add === true
                        text: "To add an app, drag its window onto the card’s Drop to add target. Escape cancels the add."
                        Layout.fillWidth: true
                        Layout.topMargin: root.theme.space(4)
                        font.pixelSize: root.theme.fontBodySmall
                    }
                }
                ShortcutsContent {
                    id: shortcutSettings
                    objectName: "shortcutSettings"
                    visible: root.pageVisible && !!root.snapshotData.available && root.page === "shortcuts"
                    Layout.fillWidth: true
                    service: root.service
                    theme: root.theme
                    kit: root.kit
                    pointerGate: gate
                    onRevealEditor: item => root.showItem(item)
                }

                ColumnLayout {
                    visible: root.pageVisible && !!root.snapshotData.available && root.page === "edit" && root.card !== null
                    Layout.fillWidth: true
                    spacing: root.theme.space(12)
                    Label { theme: root.theme; text: root.card ? root.card.name : ""; font.bold: true; Layout.fillWidth: true }
                    Label {
                        theme: root.theme
                        objectName: "ownerNote"
                        visible: root.owner !== ""
                        text: root.owner ? "Managed by " + root.owner + "." + (root.ownerNote("edit") ? " " + root.ownerNote("edit") : "") : ""
                        font.pixelSize: root.theme.fontBodySmall
                        Layout.fillWidth: true
                        Layout.topMargin: -root.theme.space(8)
                        wrapMode: Text.WordWrap
                    }
                    Repeater {
                        model: root.card ? root.card.faces : []
                        ColumnLayout {
                            id: face
                            required property var modelData
                            // The face edits apply to. A covered card's active face counts: Hyprflip turns to
                            // it before an edit. The cues that tell what is on screen (border, Showing, Show)
                            // read root.faceShown, which is false for every own face while the cover shows.
                            readonly property bool showing: !!root.card && (root.card.active === modelData.index || root.card.unfolded)
                            readonly property bool full: modelData.panes.length >= root.maxPanes
                            Layout.fillWidth: true
                            spacing: root.theme.space(5)
                            PanelSeparator { theme: root.theme; Layout.fillWidth: true }
                            RowLayout {
                                Layout.fillWidth: true
                                spacing: root.theme.space(6)
                                Label { theme: root.theme; text: root.faceName(face.modelData.index); font.bold: true; Layout.fillWidth: true }
                                Item {
                                    Layout.preferredWidth: root.theme.space(28)
                                    Layout.preferredHeight: root.theme.space(20)
                                    Accessible.role: Accessible.StaticText
                                    Accessible.name: face.modelData.panes.length === 1 ? "1 app"
                                        : face.modelData.panes.length + " apps " + (face.modelData.axis === "vertical" ? "stacked" : "beside each other")
                                    Repeater {
                                        model: face.modelData.panes.length
                                        Rectangle {
                                            required property int index
                                            readonly property bool stacked: face.modelData.axis === "vertical"
                                            readonly property int count: face.modelData.panes.length
                                            x: stacked ? 0 : index * (parent.width + root.theme.space(2)) / count
                                            y: stacked ? index * (parent.height + root.theme.space(2)) / count : 0
                                            width: stacked ? parent.width : (parent.width - root.theme.space(2) * (count - 1)) / count
                                            height: stacked ? (parent.height - root.theme.space(2) * (count - 1)) / count : parent.height
                                            color: "transparent"
                                            border.color: root.faceShown(face.modelData.index) ? root.theme.accent : root.theme.popupText
                                            border.width: 1
                                            radius: Math.min(root.theme.cornerRadius, root.theme.space(2))
                                        }
                                    }
                                }
                                Label { theme: root.theme; text: face.modelData.panes.length + " / " + root.maxPanes + " apps" }
                                Label { theme: root.theme; text: "Showing"; visible: root.faceShown(face.modelData.index); color: root.theme.accent }
                            }
                            Repeater {
                                model: face.modelData.panes
                                ColumnLayout {
                                    id: paneBlock
                                    required property var modelData
                                    required property int index
                                    readonly property bool chosen: root.paneAddress === modelData.address
                                    readonly property bool open: face.showing && chosen
                                    readonly property string appName: modelData.label
                                    readonly property int otherFace: root.nextFace(face.modelData.index)
                                    readonly property bool otherFull: !!root.card && !!root.card.faces[otherFace] && root.card.faces[otherFace].panes.length >= root.maxPanes
                                    Layout.fillWidth: true
                                    spacing: root.theme.space(4)
                                    ChoiceRow {
                                        theme: root.theme
                                        kit: root.kit
                                        // Lets Delete or x remove the app whose row has focus.
                                        readonly property string paneAddress: paneBlock.modelData.address
                                        Layout.fillWidth: true
                                        title: paneBlock.modelData.label
                                        showIcon: true
                                        appIcon: paneBlock.modelData.icon || ""
                                        detail: [paneBlock.modelData.title !== paneBlock.modelData.label ? paneBlock.modelData.title : "",
                                                 face.showing ? "" : root.canShowFace ? "Select to show " + root.faceName(face.modelData.index)
                                                     : root.manyFaces ? "On " + root.faceName(face.modelData.index) : "Select to flip to " + root.faceName(face.modelData.index)].filter(Boolean).join(" · ")
                                        selected: paneBlock.chosen
                                        pointerGate: gate
                                        enabled: face.showing || root.canShowFace || !root.manyFaces
                                        onActivated: root.choosePane(face.modelData.index, paneBlock.modelData.address, face.showing)
                                    }
                                    // The selected app's own actions sit under its row.
                                    Flow {
                                        visible: paneBlock.open
                                        Layout.fillWidth: true
                                        Layout.leftMargin: root.theme.space(38)
                                        spacing: root.theme.space(4)
                                        Action {
                                            theme: root.theme
                                            kit: root.kit
                                            text: "Replace…"
                                            accessibleName: "Replace " + paneBlock.appName
                                            enabled: !!root.caps.replace
                                            tooltipText: root.caps.replace ? "Swap in another open app" : "Update Hyprflip to replace apps"
                                            onClicked: root.edit("replace", face.modelData.index, root.paneAddress)
                                        }
                                        Action {
                                            theme: root.theme
                                            kit: root.kit
                                            text: root.manyFaces ? "Move to " + root.faceName(paneBlock.otherFace) : "Other side"
                                            accessibleName: "Move " + paneBlock.appName + " to " + root.faceName(paneBlock.otherFace)
                                            // A card left with one face of its own (under a cover) has no other side.
                                            enabled: !!root.card && root.card.faces.length > 1 && face.modelData.panes.length > 1 && !paneBlock.otherFull
                                            tooltipText: !!root.card && root.card.faces.length < 2 ? "This card has one face of its own"
                                                : face.modelData.panes.length <= 1 ? "The only app on " + root.faceName(face.modelData.index) + " stays"
                                                : paneBlock.otherFull ? root.faceName(paneBlock.otherFace) + " is full" : ""
                                            onClicked: root.edit("other_side", face.modelData.index, root.paneAddress)
                                        }
                                        // The only app of a third or fourth face leaves with its face.
                                        Action {
                                            theme: root.theme
                                            kit: root.kit
                                            text: "Remove"
                                            accessibleName: "Remove " + paneBlock.appName
                                            enabled: face.modelData.panes.length > 1 || root.manyFaces
                                            tooltipText: (face.modelData.panes.length > 1 ? "The app stays open" : root.manyFaces ? "Removes this face · The app stays open"
                                                : "The only app on " + root.faceName(face.modelData.index) + " stays · Ungroup the card instead") +
                                                (enabled && root.ownerNote("remove") ? " · " + root.ownerNote("remove") : "")
                                            onClicked: root.edit("remove", face.modelData.index, root.paneAddress)
                                        }
                                        Action {
                                            theme: root.theme
                                            kit: root.kit
                                            text: "Earlier"
                                            accessibleName: "Move " + paneBlock.appName + " earlier"
                                            visible: face.modelData.panes.length > 1
                                            enabled: paneBlock.index > 0
                                            tooltipText: "Ctrl+Up"
                                            onClicked: root.edit("previous", face.modelData.index, root.paneAddress)
                                        }
                                        Action {
                                            theme: root.theme
                                            kit: root.kit
                                            text: "Later"
                                            accessibleName: "Move " + paneBlock.appName + " later"
                                            visible: face.modelData.panes.length > 1
                                            enabled: paneBlock.index < face.modelData.panes.length - 1
                                            tooltipText: "Ctrl+Down"
                                            onClicked: root.edit("next", face.modelData.index, root.paneAddress)
                                        }
                                    }
                                }
                            }
                            // Actions for the whole face.
                            Flow {
                                Layout.fillWidth: true
                                Layout.topMargin: root.theme.space(4)
                                spacing: root.theme.space(6)
                                visible: face.showing
                                Action {
                                    theme: root.theme
                                    kit: root.kit
                                    text: face.full ? "Side full" : "Add app…"
                                    accessibleName: face.full ? root.faceName(face.modelData.index) + " is full" : "Add an app to " + root.faceName(face.modelData.index)
                                    enabled: !face.full
                                    onClicked: root.edit("add", face.modelData.index, null)
                                }
                                Action {
                                    theme: root.theme
                                    kit: root.kit
                                    text: "Pick on screen…"
                                    accessibleName: "Pick windows on screen to add to " + root.faceName(face.modelData.index)
                                    visible: !!root.caps.picker && !face.full
                                    tooltipText: "Click windows on screen to add to this face"
                                    onClicked: root.service.cardAction("pick", {face: face.modelData.index})
                                }
                                OptionGroup {
                                    theme: root.theme
                                    kit: root.kit
                                    readonly property string accessibleName: root.groupName(root.faceName(face.modelData.index) + " layout", options, value)
                                    visible: face.modelData.panes.length > 1
                                    options: [{value: "horizontal", label: "Beside"}, {value: "vertical", label: "Stacked"}]
                                    value: face.modelData.axis || "horizontal"
                                    enabled: root.caps.layout === true
                                    opacity: enabled ? 1 : 0.45
                                    Accessible.role: Accessible.Grouping
                                    Accessible.name: accessibleName
                                    Accessible.description: "Left and right choose, Enter applies"
                                    onChanged: value => { if (value !== face.modelData.axis) root.edit(value, face.modelData.index, null) }
                                }
                                Action {
                                    theme: root.theme
                                    kit: root.kit
                                    text: "Equal sizes"
                                    accessibleName: "Equal sizes on " + root.faceName(face.modelData.index)
                                    visible: face.modelData.panes.length > 1
                                    enabled: root.caps.layout === true
                                    onClicked: root.edit("balance", face.modelData.index, null)
                                }
                            }
                            Action {
                                theme: root.theme
                                kit: root.kit
                                text: (root.canShowFace ? "Show " : "Show and edit ") + root.faceName(face.modelData.index)
                                // A covered card offers its active face too: both paths turn it from the cover.
                                visible: !root.faceShown(face.modelData.index)
                                onClicked: root.canShowFace ? root.service.cardAction("face", {face: face.modelData.index}, true)
                                    : root.edit("", face.modelData.index, null)
                            }
                        }
                    }
                    Label {
                        theme: root.theme
                        Layout.fillWidth: true
                        text: "Select an app for its actions. Removed apps stay open."
                        visible: root.paneAddress === ""
                        font.pixelSize: root.theme.fontBodySmall
                    }
                    PanelSeparator { theme: root.theme; Layout.fillWidth: true }
                    Flow {
                        Layout.fillWidth: true
                        spacing: root.theme.space(6)
                        // A cover (Herdr, say) takes one of the card's faces, shown or not; Hyprflip 0.3.0-rc.26 says has_cover.
                        Action { theme: root.theme; kit: root.kit; objectName: "addFace"; text: "Add as new face…"; visible: !!root.card && root.card.kind === "container" && root.card.faces.length + (root.card.has_cover ? 1 : 0) < (root.caps.faces || 2); enabled: !(root.card && root.card.fullscreen); tooltipText: root.card && root.card.fullscreen ? "Leave fullscreen first" : root.card ? "Becomes " + root.faceName(root.card.faces.length) + " · Choose an open app" : ""; onClicked: root.edit("add_face", root.card.active, null) }
                        Action { theme: root.theme; kit: root.kit; text: "Save as…"; onClicked: root.edit("save", root.card.active, null) }
                        Action { theme: root.theme; kit: root.kit; text: "Manage saved…"; onClicked: root.edit("manage", root.card.active, null) }
                        Action { theme: root.theme; kit: root.kit; text: "Reopen missing apps"; visible: !!root.caps.repair && !!root.card && root.card.saved_names.length > 0; enabled: !(root.card && root.card.fullscreen); tooltipText: root.card && root.card.fullscreen ? "Leave fullscreen first" : ""; onClicked: root.edit("repair", root.card.active, null) }
                        Action {
                            theme: root.theme
                            kit: root.kit
                            id: ungroupButton
                            text: "Ungroup card…"
                            visible: !!root.card && root.card.kind === "container" && !root.confirmUngroup
                            enabled: !(root.card && root.card.fullscreen) && root.ungroupFace >= 0
                            tooltipText: root.card && root.card.fullscreen ? "Leave fullscreen first"
                                : root.ungroupFace < 0 ? "Every side has several apps. Remove apps until a side has one" + (root.ungroupShortcut ? ", or press " + root.ungroupShortcut + " in the card" : "")
                                : "Ends the card · Its apps stay open"
                            onClicked: root.ungroupKey = root.card.key
                        }
                    }
                    // Ungrouping ends the card, so it asks once, in place.
                    ColumnLayout {
                        visible: root.confirmUngroup
                        Layout.fillWidth: true
                        spacing: root.theme.space(6)
                        Label {
                            theme: root.theme
                            Layout.fillWidth: true
                            text: root.card ? "Ungroup “" + root.card.name + "”? Its apps stay open as separate windows." : ""
                            font.bold: true
                        }
                        Label {
                            theme: root.theme
                            objectName: "ungroupOwnerNote"
                            Layout.fillWidth: true
                            visible: text !== ""
                            text: root.ownerNote("ungroup")
                            wrapMode: Text.WordWrap
                        }
                        Flow {
                            Layout.fillWidth: true
                            spacing: root.theme.space(6)
                            Action {
                                theme: root.theme
                                kit: root.kit
                                text: "Ungroup"
                                accessibleName: root.card ? "Ungroup “" + root.card.name + "”" : "Ungroup"
                                onClicked: { root.ungroupKey = ""; root.edit("unpair", root.ungroupFace, null) }
                            }
                            Action { theme: root.theme; kit: root.kit; id: keepCard; text: "Keep card"; onClicked: { root.ungroupKey = ""; ungroupButton.forceActiveFocus() } }
                        }
                    }
                    Label { theme: root.theme; Layout.fillWidth: true; text: "Live edits do not overwrite your saved arrangement. Use Manage saved to update it."; font.pixelSize: root.theme.fontBodySmall }
                }

                ColumnLayout {
                    visible: root.pageVisible && !!root.snapshotData.available && root.page === "motion"
                    Layout.fillWidth: true
                    spacing: root.theme.space(8)
                    Label { theme: root.theme; text: "Choose a transition. Preview turns the card over and back without changing your preference."; Layout.fillWidth: true }
                    Label { theme: root.theme; text: "Animations are disabled in Hyprland or Hyprflip. Your choice is saved for when they are enabled."; Layout.fillWidth: true; visible: root.snapshotData.motion_enabled === false; color: root.theme.accent }
                    Repeater {
                        model: root.snapshotData.transition_modes || []
                        RowLayout {
                            required property var modelData
                            Layout.fillWidth: true
                            spacing: root.theme.space(6)
                            ChoiceRow {
                                theme: root.theme
                                kit: root.kit
                                Layout.fillWidth: true
                                title: modelData.label + (root.snapshotData.transition === modelData.value ? " · Current" : "")
                                detail: modelData.detail
                                checkable: true
                                selected: root.snapshotData.transition === modelData.value
                                pointerGate: gate
                                onActivated: if (root.snapshotData.transition !== modelData.value) root.service.run("transition", {mode: modelData.value})
                            }
                            Action {
                                theme: root.theme
                                kit: root.kit
                                text: "Preview"
                                accessibleName: "Preview " + modelData.label
                                visible: modelData.value !== "instant"
                                enabled: !!root.card && !root.card.unfolded && root.snapshotData.motion_enabled !== false
                                tooltipText: !root.card ? "Select a card to preview on" : root.card.unfolded ? "Fold the card first"
                                    : root.snapshotData.motion_enabled === false ? "Animations are off" : "Turn the card over and back"
                                onClicked: root.service.cardAction("preview", {mode: modelData.value})
                            }
                        }
                    }
                    PanelSeparator { theme: root.theme; Layout.fillWidth: true }
                    SectionHeader { theme: root.theme; text: "Speed"; foreground: root.theme.popupText; Layout.fillWidth: true }
                    OptionGroup {
                        theme: root.theme
                        kit: root.kit
                        id: speedGroup
                        readonly property string accessibleName: root.groupName("Speed", options, value)
                        options: [{value: 280, label: "Fast", tooltip: "280 ms"}, {value: 420, label: "Normal", tooltip: "420 ms"}, {value: 600, label: "Relaxed", tooltip: "600 ms"}]
                        value: String(root.snapshotData.duration_ms)
                        Accessible.role: Accessible.Grouping
                        Accessible.name: accessibleName
                        Accessible.description: "Left and right choose, Enter applies"
                        onChanged: value => { if (value !== speedGroup.value) root.service.run("duration", {duration_ms: Number(value)}) }
                    }
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: root.theme.space(6)
                        Label {
                            theme: root.theme
                            Layout.fillWidth: true
                            text: root.snapshotData.duration_ms === undefined ? "" : root.snapshotData.duration_ms + " ms" + (speedGroup.selectedOptionIndex() < 0 ? " · Exact time" : "")
                            font.pixelSize: root.theme.fontBodySmall
                        }
                        Action { theme: root.theme; kit: root.kit; text: root.advanced ? "Hide exact time" : "Exact time…"; onClicked: root.advanced = !root.advanced }
                    }
                    RowLayout {
                        visible: root.advanced
                        spacing: root.theme.space(6)
                        KeyField {
                            theme: root.theme
                            kit: root.kit
                            id: duration
                            Layout.fillWidth: true
                            Component.onCompleted: text = String(root.durationMs === undefined ? 420 : root.durationMs)
                            validator: IntValidator { bottom: 0; top: 2000 }
                            inputMethodHints: Qt.ImhDigitsOnly
                            Accessible.name: "Transition duration in milliseconds, 0 to 2000"
                            onAccepted: if (acceptableInput) root.service.run("duration", {duration_ms: Number(text)})
                        }
                        Label { theme: root.theme; text: "ms" }
                        Action { theme: root.theme; kit: root.kit; text: "Apply"; enabled: duration.acceptableInput; onClicked: root.service.run("duration", {duration_ms: Number(duration.text)}) }
                    }
                }
            }
        }
    }
}
