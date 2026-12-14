#!/usr/bin/env python3
"""Fast offscreen behavioral checks for keyboard, shortcut recording, focus, icons and service lifecycles."""
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

PROJECT = Path(__file__).resolve().parents[1]

FAKE_BACKEND = """#!/usr/bin/env python3
import json, os, sys, time
mode_file = os.environ['OMACARDS_TEST_BACKEND_MODE']
mode = open(mode_file).read().strip() if os.path.exists(mode_file) else 'fixture'
if sys.argv[1:2] == ['snapshot']:
    if mode == 'missing':
        sys.exit(2)
    if mode == 'hang':
        time.sleep(10)
        sys.exit(0)
    if mode == 'slow-then-fresh':
        record = os.environ['OMACARDS_TEST_BACKEND_LOG']
        open(record, 'a').write('snapshot\\n')
        n = len(open(record).readlines())
        if n == 1:
            time.sleep(0.35)
            data = json.loads(open(os.environ['OMACARDS_FIXTURE']).read())
            data['context']['workspace'] = 1
            data['context']['anchor'] = '0xold'
            print(json.dumps(data))
        else:
            data = json.loads(open(os.environ['OMACARDS_FIXTURE']).read())
            data['context']['workspace'] = 7
            data['context']['anchor'] = '0xnew'
            print(json.dumps(data))
        sys.exit(0)
    if mode == 'no-cards':
        data = json.loads(open(os.environ['OMACARDS_FIXTURE']).read())
        data['cards'] = []
        print(json.dumps(data))
        sys.exit(0)
    if mode == 'open-error-same':
        data = json.loads(open(os.environ['OMACARDS_FIXTURE']).read())
        data['context']['workspace'] = 2
        data['context']['anchor'] = '0xaaa'
        print(json.dumps(data))
        sys.exit(0)
    if mode == 'open-error-other-ws':
        data = json.loads(open(os.environ['OMACARDS_FIXTURE']).read())
        data['context']['workspace'] = 3
        data['context']['anchor'] = '0xccc'
        print(json.dumps(data))
        sys.exit(0)
    if mode == 'open-error-other-anchor':
        data = json.loads(open(os.environ['OMACARDS_FIXTURE']).read())
        data['context']['workspace'] = 2
        data['context']['anchor'] = '0xbbb'
        print(json.dumps(data))
        sys.exit(0)
    if mode == 'open-error-snap-hang':
        time.sleep(10)
        sys.exit(0)
    print(open(os.environ['OMACARDS_FIXTURE']).read().strip())
elif sys.argv[1:3] == ['run', '--request']:
    open(os.environ['OMACARDS_TEST_BACKEND_LOG'], 'a').write(sys.argv[3] + '\\n')
    if mode.startswith('open-error-'):
        print(json.dumps({'type': 'handoff', 'id': 1}), flush=True)
        sys.stdin.readline()
        msg = ('Still waiting for Telegram. Apps were left open.' if mode == 'open-error-other-anchor'
               else 'Cards open on a normal dwindle workspace. Switch this workspace back to dwindle, then try again.')
        print(json.dumps({'type': 'error', 'message': msg}), flush=True)
        sys.exit(1)
    print(json.dumps({'type': 'done', 'message': ''}), flush=True)
elif sys.argv[1:2] == ['accent-color']:
    sys.exit(0)
else:
    sys.exit(2)
"""

FAKE_FAILING_INSTALLER = """#!/usr/bin/env python3
import json, sys
print(json.dumps({'event': 'step', 'id': 'download', 'title': 'Download the pinned Hyprflip release', 'status': 'ok'}), flush=True)
print(json.dumps({'event': 'step', 'id': 'check', 'title': 'Check prerequisites', 'status': 'running'}), flush=True)
sys.exit(1)
"""

HARNESS_QML = r"""//@ pragma OmarchyLoadPatch
import QtQuick
import QtQuick.Window
import QtTest
import Quickshell
import Quickshell.Io
import qs.Commons
import qs.Commons as Commons
import qs.Ui as Ui
import "hyprcards" as Hyprcards
import "omarchy" as Cards

ShellRoot {
    id: harness
    property var original: null
    property int failures: 0
    property int actionClicks: 0
    property int keyCatcherMoves: 0
    property int keyFieldEdits: 0
    property var replies: []
    property var notifications: []

    function check(cond, msg) {
        if (!cond) {
            failures++
            console.error("FAIL: " + msg)
        }
    }

    function findBy(item, pred) {
        if (!item) return null
        if (pred(item)) return item
        for (const child of item.children || []) {
            const hit = findBy(child, pred)
            if (hit) return hit
        }
        if (item.contentItem && item.contentItem !== item) return findBy(item.contentItem, pred)
        return null
    }

    function setMode(m) {
        modeFile.setText(m)
        modeFile.waitForJob()
    }

    function readLog() {
        logFile.reload()
        logFile.waitForJob()
        return logFile.text().split("\n").filter(l => l.trim().length > 0)
    }

    function clearLog() {
        logFile.setText("")
        logFile.waitForJob()
    }

    FileView { id: modeFile; path: Quickshell.env("OMACARDS_TEST_BACKEND_MODE"); blockWrites: true; printErrors: false }
    FileView { id: logFile; path: Quickshell.env("OMACARDS_TEST_BACKEND_LOG"); blockLoading: true; blockWrites: true; printErrors: false }
    FileView {
        id: fixtureFile
        path: Quickshell.env("OMACARDS_FIXTURE")
        onLoaded: {
            harness.original = JSON.parse(text())
            runTests.start()
        }
    }

    Cards.Service {
        id: service
        snapshotTimeout: 400
        errorNotifier: function(msg) { harness.notifications = harness.notifications.concat([msg]) }
    }
    Cards.OmarchyTheme { id: omarchyTheme }
    Cards.OmarchyKit { id: omarchyKit }

    QtObject {
        id: fakeOwner
        property bool opened: false
        function dismiss() { opened = false }
        function reveal() { opened = true }
    }

    Window {
        id: w
        visible: true
        width: 468
        height: 700
        color: Commons.Color.popups.background

        // Isolated widget tests (Action, KeyField, ChoiceRow)
        Hyprcards.PanelKeyCatcher {
            id: isolatedCatcher
            width: 400; height: 200
            onMoveRequested: harness.keyCatcherMoves++
            Column {
                Hyprcards.Action {
                    id: testAction
                    theme: omarchyTheme
                    kit: omarchyKit
                    text: "Toggle"
                    onClicked: harness.actionClicks++
                }
                Hyprcards.KeyField {
                    id: digitsField
                    theme: omarchyTheme
                    kit: omarchyKit
                    width: 200
                    text: "420"
                    inputMethodHints: Qt.ImhDigitsOnly
                    onTextEdited: harness.keyFieldEdits++
                }
                Hyprcards.ChoiceRow {
                    id: noIconRow
                    theme: omarchyTheme
                    kit: omarchyKit
                    width: 200
                    title: "Plain"
                    showIcon: false
                    appIcon: "firefox"
                }
                Hyprcards.ChoiceRow {
                    id: encodedIconRow
                    theme: omarchyTheme
                    kit: omarchyKit
                    width: 200
                    title: "Custom"
                    showIcon: true
                    appIcon: Quickshell.env("OMACARDS_TEST_ICON_PATH")
                }
            }
        }

        // Full panel content
        Hyprcards.CardsContent {
            id: content
            anchors.fill: parent
            service: service
            theme: omarchyTheme
            kit: omarchyKit
        }

        TestCase { id: tc; when: windowShown }
    }

    Cards.BarWidget { id: barWidget; visible: false }

    // Async step runner for service process tests
    property var steps: []
    property int stepIndex: 0
    Timer {
        id: stepTimer
        interval: 80
        repeat: true
        onTriggered: {
            if (harness.stepIndex >= harness.steps.length) {
                stepTimer.stop()
                if (harness.failures === 0) console.log("OMACARDS_BEHAVIOR_OK")
                Qt.quit()
                return
            }
            const done = harness.steps[harness.stepIndex]()
            if (done) harness.stepIndex++
        }
    }

    Timer {
        id: runTests
        interval: 200
        onTriggered: {
            // 1. Action Spacebar fires clicked() exactly once
            testAction.forceActiveFocus()
            tc.keyClick(Qt.Key_Space)
            harness.check(harness.actionClicks === 1, "Action Space clicked count=" + harness.actionClicks)
            tc.keyClick(Qt.Key_Return)
            harness.check(harness.actionClicks === 2, "Action Return clicked count=" + harness.actionClicks)

            // 2. KeyField digits-only swallows j/k/h/l/x/Space and boundary Left/Right
            harness.keyCatcherMoves = 0
            harness.keyFieldEdits = 0
            digitsField.forceActiveFocus()
            digitsField.cursorPosition = 0
            tc.keyClick(Qt.Key_Backspace) // no-op at start: must not fire textEdited
            harness.check(harness.keyFieldEdits === 0, "Backspace at 0 fired textEdited")
            tc.keyClick(Qt.Key_Left) // boundary Left must not leak
            digitsField.cursorPosition = digitsField.length
            tc.keyClick(Qt.Key_Right) // boundary Right must not leak
            tc.keyClick(Qt.Key_J)
            tc.keyClick(Qt.Key_K)
            tc.keyClick(Qt.Key_H)
            tc.keyClick(Qt.Key_L)
            tc.keyClick(Qt.Key_X)
            tc.keyClick(Qt.Key_Space)
            harness.check(harness.keyCatcherMoves === 0, "KeyField leaked moves=" + harness.keyCatcherMoves)
            harness.check(digitsField.text === "420", "KeyField digits altered=" + digitsField.text)
            tc.keyClick(Qt.Key_5)
            harness.check(digitsField.text === "4205" && harness.keyFieldEdits === 1, "KeyField digit insert failed: text=" + digitsField.text + " edits=" + harness.keyFieldEdits)

            // 3. ChoiceRow skips hidden icon loading and percent-encodes local paths
            const hiddenImg = harness.findBy(noIconRow, i => i.fillMode !== undefined && i.source !== undefined)
            const shownImg = harness.findBy(encodedIconRow, i => i.fillMode !== undefined && i.source !== undefined)
            harness.check(!!hiddenImg && String(hiddenImg.source) === "", "Hidden icon loaded source=" + (hiddenImg && hiddenImg.source))
            harness.check(!!shownImg && String(shownImg.source).indexOf("%231/icon%3Fv%3D2.png") >= 0, "Encoded icon source=" + (shownImg && shownImg.source))

            // 4. BarWidget lazy loader starts inactive
            const loader = harness.findBy(barWidget, i => i.source !== undefined && i.active !== undefined && String(i.source).indexOf("Panel.qml") >= 0)
            harness.check(!!loader && loader.active === false, "BarWidget panelLoader should start inactive")

            // 5. ShortcutsContent: Super_L ignored, Space/Return/Enter recorded, stale conflict hidden while recording, null-key occupied safe
            const snap = JSON.parse(JSON.stringify(harness.original))
            snap.shortcuts.occupied.push({id: "phys", label: "Physical", mask: 65, key: null, keycode: 10, submap: ""})
            service.snapshot = snap
            service.context = snap.context
            service.selectedKey = "container:1"
            service.page = "shortcuts"
            tc.wait(20)
            const sc = harness.findBy(content, i => i.objectName === "shortcutSettings")
            harness.check(!!sc, "shortcutSettings found")
            sc.choose(snap.shortcuts.rows[0])
            tc.wait(20)
            // Check null-key occupied binding does not throw
            harness.check(sc.conflict(65, "1").indexOf("physical-key") >= 0, "Null-key physical conflict failed")
            // Set a conflict, then record: Notice must hide stale conflict while recording
            sc.candidateMask = 76; sc.candidateKey = "C"
            const scNotice = harness.findBy(sc, i => i.error !== undefined && i.text !== undefined && i.urgent !== undefined)
            harness.check(scNotice && scNotice.text.indexOf("Used by Edit card") >= 0, "Conflict notice should show before recording")
            sc.recording = true
            harness.check(scNotice && scNotice.text === "", "Stale conflict notice showed while recording: " + (scNotice && scNotice.text))
            // Press Super_L: must stay recording with no error
            tc.keyClick(Qt.Key_Super_L)
            harness.check(sc.recording === true && sc.error === "", "Super_L failed: rec=" + sc.recording + " error=" + sc.error)
            // Record Super+Ctrl+Alt+Space (previously swallowed by Ui.Button!)
            tc.keyClick(Qt.Key_Space, Qt.MetaModifier | Qt.ControlModifier | Qt.AltModifier)
            harness.check(sc.recording === false && sc.candidateMask === 76 && sc.candidateKey === "space",
                          "Super+Ctrl+Alt+Space failed: rec=" + sc.recording + " mask=" + sc.candidateMask + " key=" + sc.candidateKey)
            // Record Super+Ctrl+Alt+Return
            sc.recording = true
            tc.keyClick(Qt.Key_Return, Qt.MetaModifier | Qt.ControlModifier | Qt.AltModifier)
            harness.check(sc.recording === false && sc.candidateMask === 76 && sc.candidateKey === "Return",
                          "Super+Ctrl+Alt+Return failed: rec=" + sc.recording + " key=" + sc.candidateKey)
            // Record Super+Ctrl+Alt+Enter (numpad)
            sc.recording = true
            tc.keyClick(Qt.Key_Enter, Qt.MetaModifier | Qt.ControlModifier | Qt.AltModifier)
            harness.check(sc.recording === false && sc.candidateMask === 76 && sc.candidateKey === "Return",
                          "Super+Ctrl+Alt+Enter failed: rec=" + sc.recording + " key=" + sc.candidateKey)

            // 6. CardsContent: Functional Text Rule (installDriftDetail & ownerNote use Color.popups.text, not Color.muted)
            Commons.Color.muted = "#888888"
            Commons.Color.foreground = "#111111"
            const driftDetail = harness.findBy(content, i => i.objectName === "installDriftDetail")
            const ownerNote = harness.findBy(content, i => i.objectName === "ownerNote")
            harness.check(driftDetail && Qt.colorEqual(driftDetail.color, Commons.Color.popups.text), "installDriftDetail should use popups.text")
            harness.check(ownerNote && Qt.colorEqual(ownerNote.color, Commons.Color.popups.text), "ownerNote should use popups.text")

            // 7. CardsContent: empty search Down does not set cursor to -1; freshOpen clears filter
            service.page = "cards"
            tc.wait(20)
            content.filter = "zzzz-no-match"
            const searchField = harness.findBy(content, i => i.objectName === "librarySearch")
            searchField.forceActiveFocus()
            tc.keyClick(Qt.Key_Down)
            harness.check(content.cursor === 0, "Down on empty search set cursor=" + content.cursor)
            service.freshOpen()
            harness.check(content.filter === "" && content.cursor === 0, "freshOpen should clear filter")

            // 8. CardsContent: question select mode focuses row 0 directly so Space activates and j moves to row 1
            service.question = {id: 42, mode: "select", prompt: "Pick", choices: [{value: "v1", label: "First"}, {value: "v2", label: "Second"}]}
            tc.wait(20)
            harness.check(w.activeFocusItem && w.activeFocusItem.title === "First", "Question focusEntry should focus row 0, got " + (w.activeFocusItem && w.activeFocusItem.title))
            tc.keyClick(Qt.Key_J)
            harness.check(w.activeFocusItem && w.activeFocusItem.title === "Second", "Question j should move to row 1, got " + (w.activeFocusItem && w.activeFocusItem.title))
            service.question = null

            // 9. CardsContent: duration draft survives unrelated snapshot refresh
            service.page = "motion"
            content.advanced = true
            const durField = harness.findBy(content, i => i.inputMethodHints === Qt.ImhDigitsOnly && i !== digitsField)
            harness.check(!!durField && durField.text === "420", "duration field init=" + (durField && durField.text))
            durField.forceActiveFocus()
            durField.text = "555"
            const snap2 = JSON.parse(JSON.stringify(harness.original))
            snap2.cards[0].name = "Renamed card"
            service.snapshot = snap2
            harness.check(durField.text === "555", "Unrelated refresh clobbered duration draft: " + durField.text)

            // 10. Settings / Shortcuts stay hidden when snapshot.available is false
            service.snapshot = {available: false, cards: [], saved: [], capabilities: {}}
            service.page = "shortcuts"
            harness.check(!sc.visible, "ShortcutsContent must hide when Hyprflip is unavailable")

            // 11. Card appearance is disabled and no-op preference click does not spawn backend
            harness.clearLog()
            harness.setMode("fixture")
            service.snapshot = JSON.parse(JSON.stringify(harness.original))
            service.context = service.snapshot.context
            service.page = "settings"
            const appGroup = harness.findBy(content, i => i.accessibleName && i.accessibleName.indexOf("Card appearance") === 0)
            harness.check(!appGroup, "Card appearance should be hidden while disabled")
            const spacingGroup = harness.findBy(content, i => i.accessibleName && i.accessibleName.indexOf("App spacing") === 0)
            harness.check(!!spacingGroup, "spacingGroup found")
            spacingGroup.changed("12") // already "12" (Compact)
            harness.check(!service.busy, "Clicking already-selected spacing should not spawn helper")

            // Async process tests:
            let started = false
            harness.steps = [
                // Step A: Failed first-time install preserves its error notice across post-install refresh
                function() {
                    if (!started) {
                        started = true
                        harness.setMode("missing")
                        service.snapshot = {available: false, cards: [], saved: [], capabilities: {}}
                        service.hyprflipState = "missing"
                        service.installHyprflip()
                        return false
                    }
                    if (service.busy || service.refreshing) return false
                    // Wait one more tick for Qt.callLater refresh(false) to launch and finish
                    if (!harness._checkedInstallOnce) { harness._checkedInstallOnce = true; return false }
                    if (service.refreshing) return false
                    harness.check(service.failed === true, "Failed install should keep failed=true after refresh")
                    harness.check(service.notice === "Check prerequisites failed.", "Failed install notice was clobbered: " + service.notice)
                    harness.check(service.installSteps.every(s => s.status !== "running"), "Running step stayed stuck after crash")
                    // Periodic refresh while open must also preserve it
                    service.refresh(true)
                    started = false
                    return true
                },
                function() {
                    if (service.refreshing) return false
                    harness.check(service.failed === true && service.notice === "Check prerequisites failed.", "Periodic refresh clobbered install error: " + service.notice)
                    // Step B: Hung snapshot hits deadline and reports timeout without claiming missing
                    harness.setMode("hang")
                    service.installSteps = []
                    service.hyprflipState = "ready"
                    service.owner = fakeOwner
                    service.pendingOwner = fakeOwner
                    fakeOwner.opened = false
                    service.refresh(false)
                    return true
                },
                function() {
                    if (service.refreshing) return false
                    harness.check(service.failed === true && service.notice.indexOf("did not answer in time") >= 0, "Snapshot timeout notice=" + service.notice)
                    harness.check(service.hyprflipState === "ready", "Snapshot timeout should not flip state to missing: " + service.hyprflipState)
                    harness.check(fakeOwner.opened === true, "Snapshot timeout should reveal pending panel with notice")
                    // Step C: prepareOpen refresh(false) during in-flight background refresh(true) chains fresh context
                    harness.clearLog()
                    harness.setMode("slow-then-fresh")
                    service.snapshot = JSON.parse(JSON.stringify(harness.original))
                    service.context = {workspace: 1, anchor: "0xold"}
                    fakeOwner.opened = false
                    service.refresh(true)
                    service.prepareOpen(fakeOwner)
                    return true
                },
                function() {
                    if (service.refreshing || service.pendingFreshRefresh || !fakeOwner.opened) return false
                    harness.check(service.context && service.context.workspace === 7 && service.context.anchor === "0xnew",
                                  "Stale poll overwrote fresh open context: " + JSON.stringify(service.context))
                    // Step D: Disappearing card exits edit page back to cards
                    service.page = "edit"
                    harness.setMode("no-cards")
                    service.refresh(true)
                    return true
                },
                function() {
                    if (service.refreshing) return false
                    harness.check(service.page === "cards", "Edit page should return to cards when card disappears, got " + service.page)
                    // Step E: Failed card open on same workspace & anchor reopens panel (even with Hyprland.focusedWorkspace null) and skips fallback notification
                    harness.notifications = []
                    harness._waitedReturn = false
                    harness.setMode("open-error-same")
                    service.snapshot = JSON.parse(JSON.stringify(harness.original))
                    service.context = {workspace: 2, anchor: "0xaaa"}
                    service.owner = fakeOwner
                    fakeOwner.opened = true
                    service.run("open", {name: "Comms", recipe_token: "tok"})
                    return true
                },
                function() {
                    if (service.busy || service.refreshing) return false
                    if (!harness._waitedReturn) { harness._waitedReturn = true; return false }
                    if (service.refreshing) return false
                    harness.check(fakeOwner.opened === true, "Failed open on same workspace/anchor should reopen panel")
                    harness.check(service.failed === true && service.notice.indexOf("dwindle") >= 0, "Failed open notice=" + service.notice)
                    harness.check(harness.notifications.length === 0, "Reopened panel should not also send desktop notification: " + JSON.stringify(harness.notifications))
                    // Step F: Failed card open after switching workspace does not reopen panel, and sends fallback desktop notification
                    harness.notifications = []
                    harness._waitedReturn = false
                    harness.setMode("open-error-other-ws")
                    service.snapshot = JSON.parse(JSON.stringify(harness.original))
                    service.context = {workspace: 2, anchor: "0xaaa"}
                    service.owner = fakeOwner
                    fakeOwner.opened = true
                    service.run("open", {name: "Comms", recipe_token: "tok"})
                    return true
                },
                function() {
                    if (service.busy || service.refreshing) return false
                    if (!harness._waitedReturn) { harness._waitedReturn = true; return false }
                    if (service.refreshing) return false
                    harness.check(fakeOwner.opened === false, "Failed open on different workspace must not reopen panel")
                    harness.check(harness.notifications.length === 1 && harness.notifications[0].indexOf("dwindle") >= 0,
                                  "Failed open on different workspace should send fallback notification: " + JSON.stringify(harness.notifications))
                    // Step G: Failed card open after focus moved to another window on same workspace does not steal focus, and notifies
                    harness.notifications = []
                    harness._waitedReturn = false
                    harness.setMode("open-error-other-anchor")
                    service.snapshot = JSON.parse(JSON.stringify(harness.original))
                    service.context = {workspace: 2, anchor: "0xaaa"}
                    service.owner = fakeOwner
                    fakeOwner.opened = true
                    service.run("open", {name: "Comms", recipe_token: "tok"})
                    return true
                },
                function() {
                    if (service.busy || service.refreshing) return false
                    if (!harness._waitedReturn) { harness._waitedReturn = true; return false }
                    if (service.refreshing) return false
                    harness.check(fakeOwner.opened === false, "Failed open with changed focus must not steal focus by reopening")
                    harness.check(harness.notifications.length === 1 && harness.notifications[0].indexOf("Telegram") >= 0,
                                  "Failed open with changed focus should send fallback notification: " + JSON.stringify(harness.notifications))
                    // Step H: Failed card open whose follow-up snapshot times out keeps real error and notifies instead of reopening blindly
                    harness.notifications = []
                    harness._waitedReturn = false
                    harness.setMode("open-error-snap-hang")
                    service.snapshot = JSON.parse(JSON.stringify(harness.original))
                    service.context = {workspace: 2, anchor: "0xaaa"}
                    service.owner = fakeOwner
                    fakeOwner.opened = true
                    service.run("open", {name: "Comms", recipe_token: "tok"})
                    return true
                },
                function() {
                    if (service.busy || service.refreshing) return false
                    if (!harness._waitedReturn) { harness._waitedReturn = true; return false }
                    if (service.refreshing) return false
                    harness.check(fakeOwner.opened === false, "Failed open with timed-out snapshot must not reopen blindly")
                    harness.check(service.notice.indexOf("dwindle") >= 0, "Timed-out post-op snapshot clobbered operation error: " + service.notice)
                    harness.check(harness.notifications.length === 1 && harness.notifications[0].indexOf("dwindle") >= 0,
                                  "Failed open with timed-out snapshot should notify original error: " + JSON.stringify(harness.notifications))
                    return true
                }
            ]
            stepTimer.start()
        }
    }
    property bool _checkedInstallOnce: false
    property bool _waitedReturn: false
}
"""


def main():
    with tempfile.TemporaryDirectory(prefix='omacards-behavior-') as directory:
        root = Path(directory)
        for name in ('Ui', 'Commons'):
            (root / name).symlink_to('/usr/share/omarchy/shell/' + name)
        for name in ('runtime', 'config', 'cache'):
            (root / name).mkdir(mode=0o700)
        shutil.copytree(PROJECT / 'hyprcards', root / 'hyprcards')
        shutil.copytree(PROJECT / 'omarchy', root / 'omarchy')
        backend = root / 'fake-backend.py'
        backend.write_text(FAKE_BACKEND)
        installer = root / 'fake-installer.py'
        installer.write_text(FAKE_FAILING_INSTALLER)
        icon_dir = root / 'my app #1'
        icon_dir.mkdir()
        icon_path = icon_dir / 'icon?v=2.png'
        shutil.copy2(PROJECT / 'preview.png', icon_path)
        (root / 'shell.qml').write_text(HARNESS_QML)
        env = os.environ | dict(
            XDG_RUNTIME_DIR=str(root / 'runtime'),
            XDG_CONFIG_HOME=str(root / 'config'),
            XDG_CACHE_HOME=str(root / 'cache'),
            QT_QPA_PLATFORM='offscreen',
            QT_QPA_PLATFORMTHEME='',
            QT_QUICK_BACKEND='software',
            LIBGL_ALWAYS_SOFTWARE='1',
            OMACARDS_FIXTURE=str(PROJECT / 'tests/fixture.json'),
            OMACARDS_BACKEND=str(backend),
            OMACARDS_INSTALLER=str(installer),
            OMACARDS_OMARELAY=str(root / 'no-omarelay/ovis.py'),
            OMACARDS_TEST_BACKEND_MODE=str(root / 'mode.txt'),
            OMACARDS_TEST_BACKEND_LOG=str(root / 'backend.log'),
            OMACARDS_TEST_ICON_PATH=str(icon_path),
        )
        env.pop('WAYLAND_DISPLAY', None)
        env.pop('DISPLAY', None)
        result = subprocess.run(['quickshell', '-p', str(root), '--no-color'], env=env,
                                capture_output=True, text=True, timeout=60)
        log = result.stdout + result.stderr
        allowed = ('Unable to find hyprland socket', 'Type Ui.KeyboardPanel unavailable', 'No PanelWindow backend loaded')
        unexpected = [line for line in log.splitlines()
                      if ('ERROR' in line or 'WARN scene' in line or 'FAIL:' in line)
                      and not any(a in line for a in allowed)]
        if unexpected or result.returncode != 0 or 'OMACARDS_BEHAVIOR_OK' not in log:
            print(log, file=sys.stderr)
            raise SystemExit(1)
        print('Behavior checks passed.')


if __name__ == '__main__':
    main()
