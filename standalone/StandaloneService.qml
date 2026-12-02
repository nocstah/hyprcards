import QtQuick
import Quickshell
import "../hyprcards" as Hyprcards

// Standalone Hyprland service extending Hyprcards.CardsService with zero Omarchy dependencies.
Hyprcards.CardsService {
    id: root
    property var theme: null

    appName: "Hyprcards"
    logTag: "hyprcards"
    desktopName: "Hyprland"
    canInstallPackages: false
    hyprflipSource: (Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share")) + "/hyprcards/hyprflip"
    accentHex: theme ? theme.accentHex : ""

    function standaloneStatusObject() {
        return Object.assign(root.statusObject(), {
            running: true,
            installing: root.installing,
            opening: root.opening ? root.opening.name : "",
            quiet: root.quiet,
            hyprflipState: root.hyprflipState
        })
    }
}
