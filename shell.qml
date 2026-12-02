import QtQuick
import Quickshell
import Quickshell.Io
import "standalone" as Standalone

// Standalone Hyprcards Quickshell entrypoint (no Omarchy shell required).
// Lives at the repository root so both `standalone/` and `hyprcards/` sit
// inside Quickshell's `-p` config root. Run via `hyprcards daemon` or
// `quickshell -p <path-to-hyprcards>`.
ShellRoot {
    id: root

    Standalone.StandaloneTheme { id: theme }
    Standalone.StandaloneKit { id: kit }
    Standalone.StandaloneService { id: service; theme: theme }

    // Load the layer-shell popup on first open so `hyprcards daemon` stays light at idle.
    Loader {
        id: popupLoader
        active: false
    }

    function ensurePopup() {
        if (!popupLoader.item) {
            popupLoader.active = true
            popupLoader.setSource(Qt.resolvedUrl("standalone/StandalonePopup.qml"), {
                service: service,
                theme: theme,
                kit: kit
            })
        }
        return popupLoader.item
    }

    IpcHandler {
        target: "hyprcards"

        function open(page: string): string {
            const valid = ["cards", "library", "edit", "settings", "motion", "shortcuts"]
            service.requestedPage = valid.indexOf(page) >= 0 ? page : "cards"
            const p = root.ensurePopup()
            if (!p) return "unavailable"
            p.open()
            return "ok"
        }

        function toggle(page: string): string {
            const valid = ["cards", "library", "edit", "settings", "motion", "shortcuts"]
            const target = valid.indexOf(page) >= 0 ? page : "cards"
            const current = popupLoader.item
            if (current && current.opened && (target === "cards" || target === "library" ? service.page === "cards" : service.page === target)) {
                service.dismiss()
                return "closed"
            }
            service.requestedPage = target
            const p = root.ensurePopup()
            if (!p) return "unavailable"
            p.open()
            return "ok"
        }

        function close(): void {
            service.dismiss()
        }

        function status(): string {
            return JSON.stringify(service.standaloneStatusObject())
        }

        function reloadConfig(): string {
            theme.reloadConfig()
            return "ok"
        }
    }
}
