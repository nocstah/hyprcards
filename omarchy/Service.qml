import QtQuick
import Quickshell
import Quickshell.Io
import qs.Commons
import "../hyprcards" as Hyprcards

// Omarchy shell plugin service for OmaCards (built on Hyprcards and Hyprflip).
// Keeps the io.github.nocstah.omacards plugin ID, omacards IPC target,
// live Omarchy theme accent sync and omarchy-pkg-add build-tool flow intact.
Hyprcards.CardsService {
    id: root
    property var shell: null
    property var manifest: null
    property string omarchyPath: ""
    readonly property string pluginId: "io.github.nocstah.omacards"

    appName: "OmaCards"
    logTag: "omacards"
    desktopName: "Omarchy"
    canInstallPackages: true
    hyprflipSource: Quickshell.env("HOME") + "/.local/share/omacards/hyprflip"
    installingHintText: "You can close this panel. Installing continues, and the bar button shows when it is done."
    // The accent ring follows the Omarchy theme; Hyprflip only stores a color.
    accentHex: colorToHex(Color.accent)

    // The password is typed in a visible Omarchy terminal; OmaCards itself
    // never runs sudo. The launcher returns at once, so watch for the result.
    packageInstaller: function() {
        if (root.busy || root.missingPackages.length === 0) return
        packageLauncher.command = ["omarchy-launch-floating-terminal-with-presentation", "omarchy-pkg-add " + root.missingPackages.join(" ")]
        packageLauncher.running = true
        root.awaitingPackages = true
        packageDeadline.restart()
    }

    Process { id: packageLauncher }
    Process {
        id: packageCheck
        onExited: (exitCode, exitStatus) => {
            if (exitCode !== 0 || !root.awaitingPackages || root.busy || root.refreshing) return
            root.awaitingPackages = false
            packageDeadline.stop()
            root.installHyprflip()
        }
    }
    // Only while the panel is open and waiting on the terminal.
    Timer {
        interval: 2000
        repeat: true
        running: root.awaitingPackages && root.owner !== null && root.owner.opened && !root.busy
        onTriggered: if (!packageCheck.running) {
            packageCheck.command = ["pacman", "-Q"].concat(root.missingPackages)
            packageCheck.running = true
        }
    }
    Timer {
        id: packageDeadline
        interval: 600000
        onTriggered: root.awaitingPackages = false
    }

    IpcHandler {
        target: "omacards"
        function status(): string { return JSON.stringify(root.statusObject()) }
        function close(): void { root.dismiss() }
        function open(page: string): string {
            if (!root.shell) return "unavailable"
            root.requestedPage = ["cards", "library", "edit", "settings", "motion", "shortcuts"].indexOf(page) >= 0 ? page : "cards"
            return root.shell.summon(root.pluginId, "") ? "ok" : "unavailable"
        }
    }
}
