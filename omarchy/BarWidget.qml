import QtQuick
import qs.Ui as Ui

Ui.BarWidget {
    id: root
    moduleName: "io.github.nocstah.omacards"
    readonly property var service: bar && bar.shell ? bar.shell.serviceFor(moduleName) : null
    readonly property bool opened: panelLoader.item ? panelLoader.item.opened : false
    readonly property bool popoutSwitchClosing: panelLoader.item ? panelLoader.item.popoutSwitchClosing : false
    implicitWidth: button.implicitWidth
    implicitHeight: button.implicitHeight
    function ensurePanel() {
        if (!panelLoader.active) panelLoader.active = true
        injectPanel()
        return panelLoader.item
    }
    function injectPanel() {
        const panel = panelLoader.item
        if (!panel) return
        panel.bar = root.bar
        panel.anchorItem = button
        panel.hostWidget = root
        panel.service = root.service
    }
    function open() { ensurePanel(); if (service) service.prepareOpen(root) }
    function reveal() { const panel = ensurePanel(); if (panel) panel.reveal() }
    function dismiss() { if (panelLoader.item) panelLoader.item.controller.hide() }
    function close() { if (service) service.dismiss(); else dismiss() }
    function closeForPopoutSwitch() {
        const panel = panelLoader.item
        if (panel) panel.popoutSwitchClosing = true
        close()
        if (panel) Qt.callLater(function() { if (panel) panel.popoutSwitchClosing = false })
    }
    onBarChanged: injectPanel()
    onServiceChanged: injectPanel()
    Component.onDestruction: if (service) service.detachOwner(root)
    // Load the popup tree on first open instead of eagerly on every monitor at shell startup.
    Loader {
        id: panelLoader
        active: false
        source: Qt.resolvedUrl("Panel.qml")
        visible: false
        onLoaded: { root.injectPanel(); Qt.callLater(root.injectPanel) }
    }
    Ui.BarIconButton {
        id: button
        anchors.fill: parent
        bar: root.bar
        text: "󰘸" // Material Design cards-outline, from Omarchy's Nerd Font.
        active: root.opened || !!(root.service && (root.service.busy || root.service.applyingTemplate))
        tooltipText: !root.service ? "OmaCards · Open, edit and flip cards"
            : root.service.busy ? (root.service.installing ? "OmaCards · Installing Hyprflip… Click for progress"
                : root.service.opening ? "OmaCards · Opening “" + root.service.opening.name + "”… Click for progress"
                : root.service.quiet ? "OmaCards · Saving your preference…"
                : "OmaCards · Working on your card… Click for progress")
            : root.service.templateApplying ? "OmaCards · Applying “" + root.service.templateApplying.name + "”…"
            : "OmaCards · Open, edit and flip cards"
        onPressed: pressedButton => { if (pressedButton === undefined || pressedButton === Qt.LeftButton) root.opened ? root.close() : root.open() }
    }
}
