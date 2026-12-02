import QtQuick
import QtQuick.Window
import Quickshell
import Quickshell.Io
import "hyprcards" as Hyprcards
import "standalone" as Standalone

// Standalone Hyprcards offscreen verification — runs with zero Omarchy shell libraries.
ShellRoot {
    id: harness
    property int step: 0
    property var original: null
    property var shots: [
        "cards-dark", "cards-light", "edit-dark", "settings-dark", "settings-light",
        "shortcuts-dark", "motion-dark", "question-dark",
        "install-missing", "install-progress", "narrow", "scaled", "custom-config"
    ]

    function fail(msg) { console.error("FAIL: " + msg) }

    function visibleItems(item, test, found, seen) {
        found = found || []; seen = seen || new Set()
        if (!item || seen.has(item)) return found
        seen.add(item)
        if (item.visible && test(item)) found.push(item)
        for (const child of item.children || []) visibleItems(child, test, found, seen)
        if (item.contentItem && item.contentItem !== item) visibleItems(item.contentItem, test, found, seen)
        return found
    }

    function findItem(item, name) {
        if (!item) return null
        if (item.objectName === name) return item
        for (const child of item.children || []) { const hit = findItem(child, name); if (hit) return hit }
        return null
    }

    function focusName() { return window.activeFocusItem ? content.focusKey(window.activeFocusItem) : "none" }

    function checkShot(name) {
        // Standalone UI must never leak Omarchy-branded copy.
        const omarchyText = visibleItems(content, i => typeof i.text === "string" && i.text.indexOf("Omarchy") >= 0)
        if (omarchyText.length) fail(name + " leaked Omarchy text: " + omarchyText.map(i => i.text).join(" | "))

        if (name === "cards-dark") {
            if (service.appName !== "Hyprcards" || service.desktopName !== "Hyprland" || service.canInstallPackages)
                fail("Unexpected standalone service host properties")
            if (theme.parseBorderHex('{"custom":"ee89b4fa ee74c7ec 45deg"}') !== "#89B4FA")
                fail("parseBorderHex failed for gradient active_border")
            if (theme.parseBorderHex('{"custom":"0xffa6e3a1"}') !== "#A6E3A1")
                fail("parseBorderHex failed for 0xAARRGGBB")
            if (service.standaloneStatusObject().running !== true)
                fail("standaloneStatusObject missing running:true")
            console.log("HYPRCARDS_CHECKED cards-dark")
        }
        if (name === "cards-light") {
            if (theme.dark !== false) fail("cards-light should set theme.dark=false")
            console.log("HYPRCARDS_CHECKED cards-light")
        }
        if (name === "settings-dark") {
            const navToggle = findItem(content, "navigationToggle")
            if (!navToggle || navToggle.label !== "Move whole cards with Hyprland’s keys")
                fail("Wrong standalone navigation toggle label: " + (navToggle && navToggle.label))
            content.focusEntry()
            const expected = [
                [() => content.moveFocus(0, 1), "accessibleName:Back"],
                [() => content.moveFocus(1, 0), "accessibleName:Close"],
                [() => content.moveFocus(0, 1), "title:Motion"],
                [() => content.moveFocus(0, 1), "title:Keyboard shortcuts"],
                [() => content.moveFocus(0, 1), "accessibleName:Card appearance, Classic tabs selected"],
                [() => content.moveFocus(0, 1), "accessibleName:App spacing, Compact selected"],
                [() => { content.focusables().find(i => content.focusKey(i) === "accessibleName:Back").forceActiveFocus(); content.moveTab(-1) },
                 "label:Move whole cards with Hyprland’s keys"]
            ]
            for (const [move, want] of expected) {
                move()
                if (focusName() !== want) fail("Standalone settings keyboard expected " + want + ", got " + focusName())
            }
            console.log("HYPRCARDS_CHECKED settings-dark")
        }
        if (name === "shortcuts-dark") {
            const sc = findItem(content, "shortcutSettings")
            if (!sc || !sc.visible) fail("shortcutSettings should be visible")
            console.log("HYPRCARDS_CHECKED shortcuts-dark")
        }
        if (name === "install-progress") {
            const pkgBtn = findItem(content, "installPackages")
            if (pkgBtn && pkgBtn.visible) fail("Standalone must hide Omarchy installPackages button")
            const fixShown = visibleItems(content, i => typeof i.text === "string" && i.text === "sudo pacman -S --needed cmake ninja")
            if (!fixShown.length) fail("Standalone install-progress should still display copyable fix command")
            console.log("HYPRCARDS_CHECKED install-progress")
        }
        if (name === "custom-config") {
            if (theme.accentHex !== "#CBA6F7" || theme.cornerRadius !== 12 || theme.position !== "center")
                fail("Custom config did not apply: " + theme.accentHex + " / " + theme.cornerRadius + " / " + theme.position)
            console.log("HYPRCARDS_CHECKED custom-config")
        }
    }

    Standalone.StandaloneTheme { id: theme }
    Standalone.StandaloneKit { id: kit }
    Standalone.StandaloneService { id: service; theme: theme }

    // Compile StandalonePopup too, without mapping a layer-shell surface offscreen.
    Loader {
        id: popupCheck
        visible: false
        Component.onCompleted: setSource(Qt.resolvedUrl("standalone/StandalonePopup.qml"), {service: service, theme: theme, kit: kit})
    }

    FileView {
        path: Quickshell.env("HYPRCARDS_FIXTURE")
        onLoaded: {
            harness.original = JSON.parse(text())
            service.snapshot = JSON.parse(text())
            service.context = service.snapshot.context
            service.selectedKey = "container:1"
            theme.applyConfig({theme: "dark", accent: "#89B4FA"})
            capture.start()
        }
    }

    Window {
        id: window
        visible: true
        width: 468
        height: 700
        color: theme.popupBackground
        Rectangle {
            id: area
            anchors.fill: parent
            color: theme.popupBackground
            border.color: theme.popupBorder
            border.width: 1
            radius: theme.cornerRadius
            Hyprcards.CardsContent {
                id: content
                anchors.fill: parent
                anchors.margins: theme.space(14)
                service: service
                theme: theme
                kit: kit
            }
        }
    }

    Timer {
        id: capture
        interval: 350
        repeat: true
        onTriggered: {
            const name = harness.shots[harness.step]
            area.grabToImage(function(result) {
                if (!result.saveToFile(Quickshell.env("HYPRCARDS_CAPTURE_DIR") + "/standalone-" + name + ".png"))
                    throw new Error("Standalone capture failed: " + name)
                harness.checkShot(name)
                harness.step++
                if (harness.step === harness.shots.length) {
                    console.log("HYPRCARDS_STANDALONE_CAPTURE_OK")
                    Qt.quit()
                    return
                }
                const next = harness.shots[harness.step]
                window.width = 468; window.height = 700
                service.question = null
                service.installSteps = []
                service.hyprflipState = "ready"
                service.failed = false
                service.notice = ""
                service.missingPackages = []
                service.awaitingPackages = false
                service.snapshot = JSON.parse(JSON.stringify(harness.original))
                service.context = service.snapshot.context
                service.selectedKey = "container:1"
                theme.applyConfig({theme: next.endsWith("-light") ? "light" : "dark", accent: next.endsWith("-light") ? "#2255AA" : "#89B4FA"})

                if (next === "edit-dark") service.page = "edit"
                else if (next.startsWith("settings-")) service.page = "settings"
                else if (next === "shortcuts-dark") {
                    service.page = "shortcuts"
                    const sc = harness.findItem(content, "shortcutSettings")
                    sc.choose(service.snapshot.shortcuts.rows[0])
                } else if (next === "motion-dark") service.page = "motion"
                else service.page = "cards"

                if (next === "question-dark") {
                    service.question = {
                        id: 1, mode: "select",
                        prompt: "Choose an app for the back · Gmail stays on the front",
                        choices: [
                            {value: "a", label: "WhatsApp", detail: "Workspace 2"},
                            {value: "b", label: "Telegram", detail: "Workspace 2"}
                        ]
                    }
                }
                if (next === "install-missing" || next === "install-progress") {
                    service.snapshot = {available: false, cards: [], saved: [], capabilities: {}}
                    service.hyprflipState = "missing"
                    service.notice = service.missingNoticeText
                }
                if (next === "install-progress") {
                    service.failed = true
                    service.notice = "Check prerequisites failed."
                    service.installSteps = [
                        {event: "step", id: "download", title: "Download the pinned Hyprflip release", status: "ok", detail: "Hyprflip v0.3.0-rc.31"},
                        {event: "step", id: "check", title: "Check prerequisites", status: "failed", detail: "Missing cmake, ninja", fix: "sudo pacman -S --needed cmake ninja"}
                    ]
                    service.missingPackages = service.packagesFrom(service.installSteps[1].fix)
                }
                if (next === "narrow") { window.width = 340; window.height = 550 }
                if (next === "scaled") {
                    window.width = 620; window.height = 920
                    theme.applyConfig({theme: "dark", accent: "#89B4FA", spacingScale: 1.4, fontSize: 16})
                }
                if (next === "custom-config") {
                    theme.applyConfig({
                        theme: "dark",
                        accent: "#cba6f7",
                        position: "center",
                        cornerRadius: 12,
                        colors: {background: "#1e1e2e", foreground: "#cdd6f4", border: "#585b70"}
                    })
                }
            })
        }
    }
}
