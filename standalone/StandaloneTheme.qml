import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Hyprland
import "../hyprcards" as Hyprcards

// Standalone Hyprland theme adapter. Follows system dark/light color scheme
// by default, optionally tracks Hyprland's active border color for accent,
// and live-reloads overrides from ~/.config/hyprcards/config.json.
Hyprcards.DefaultTheme {
    id: root

    property string configPath: Quickshell.env("HYPRCARDS_CONFIG")
        || ((Quickshell.env("XDG_CONFIG_HOME") || (Quickshell.env("HOME") + "/.config")) + "/hyprcards/config.json")
    property var userConfig: ({})
    property string themeMode: typeof userConfig.theme === "string" ? userConfig.theme.toLowerCase() : "auto"
    property string accentSetting: typeof userConfig.accent === "string" ? userConfig.accent : "hyprland"
    property string hyprlandAccent: ""
    property string position: validPosition(userConfig.position) ? userConfig.position : "top-right"
    property int margin: numberOr(userConfig.margin, 12, 0, 200)
    property int popupWidth: numberOr(userConfig.width, 440, 280, 960)
    property int popupMaxHeight: numberOr(userConfig.maxHeight, 680, 320, 1600)
    property string layer: userConfig.layer === "top" ? "top" : "overlay"

    readonly property bool systemDark: Qt.styleHints.colorScheme !== Qt.ColorScheme.Light
    readonly property var colorOverrides: userConfig && typeof userConfig.colors === "object" && !Array.isArray(userConfig.colors) ? userConfig.colors : ({})
    readonly property string resolvedAccentSource: /^#[0-9A-Fa-f]{6}$/.test(accentSetting) ? accentSetting
        : (accentSetting === "hyprland" && hyprlandAccent ? hyprlandAccent : (dark ? "#89b4fa" : "#2255aa"))

    dark: themeMode === "dark" ? true : themeMode === "light" ? false : systemDark
    spacingScale: numberOr(userConfig.spacingScale, 1.0, 0.5, 3.0)
    fontBaseSize: numberOr(userConfig.fontSize, 12, 8, 32)
    cornerRadius: numberOr(userConfig.cornerRadius, 8, 0, 24)
    fontFamily: typeof userConfig.fontFamily === "string" && userConfig.fontFamily.trim() ? userConfig.fontFamily.trim() : "monospace"

    background: colorOr(colorOverrides.background, dark ? "#181b20" : "#f7f5f0")
    popupBackground: colorOr(colorOverrides.popupBackground || colorOverrides.background, dark ? "#1c2026" : "#faf8f3")
    popupText: colorOr(colorOverrides.popupText || colorOverrides.foreground, dark ? "#e6e9ef" : "#242424")
    popupBorder: colorOr(colorOverrides.popupBorder || colorOverrides.border, dark ? "#384152" : "#cbc6bc")
    foreground: colorOr(colorOverrides.foreground, dark ? "#e6e9ef" : "#242424")
    accent: colorOr(colorOverrides.accent, resolvedAccentSource)
    urgent: colorOr(colorOverrides.urgent, dark ? "#ff453a" : "#d93025")
    muted: colorOr(colorOverrides.muted, dark ? "#9ba6b5" : "#666666")

    readonly property string accentHex: "#" + [accent.r, accent.g, accent.b]
        .map(c => Math.max(0, Math.min(255, Math.round((c || 0) * 255))).toString(16).padStart(2, "0")).join("").toUpperCase()

    function validPosition(value) {
        return ["top-right", "top-center", "top-left", "center", "bottom-right", "bottom-center", "bottom-left"].indexOf(value) >= 0
    }
    function numberOr(value, fallback, min, max) {
        const n = Number(value)
        if (!isFinite(n) || value === null || value === undefined || value === "") return fallback
        return Math.max(min, Math.min(max, n))
    }
    function colorOr(value, fallback) {
        return typeof value === "string" && /^#([0-9A-Fa-f]{6}|[0-9A-Fa-f]{8}|[0-9A-Fa-f]{3})$/.test(value.trim())
            ? value.trim() : fallback
    }
    function parseBorderHex(raw) {
        try {
            const data = JSON.parse(raw)
            const text = String(data.custom || data.str || "")
            const m = /\b(?:0x)?[0-9a-fA-F]{2}([0-9a-fA-F]{6})\b/.exec(text)
            if (m) return "#" + m[1].toUpperCase()
            const m6 = /#([0-9a-fA-F]{6})\b/.exec(text)
            if (m6) return "#" + m6[1].toUpperCase()
        } catch (error) {}
        return ""
    }
    function applyConfig(obj) {
        userConfig = (obj && typeof obj === "object" && !Array.isArray(obj)) ? obj : ({})
        if (accentSetting === "hyprland") readHyprlandAccent()
    }
    function applyConfigText(raw) {
        const trimmed = (raw || "").trim()
        if (!trimmed) { applyConfig({}); return }
        try {
            applyConfig(JSON.parse(trimmed))
        } catch (error) {
            console.warn("[hyprcards] invalid config.json: " + error)
        }
    }
    function reloadConfig() {
        configFile.reload()
        if (accentSetting === "hyprland") readHyprlandAccent()
    }
    function readHyprlandAccent() {
        if (!Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") || hyprAccentProcess.running) return
        hyprAccentProcess.running = true
    }

    property FileView _configFile: FileView {
        id: configFile
        path: root.configPath
        watchChanges: true
        printErrors: false
        onLoaded: root.applyConfigText(text())
        onFileChanged: reload()
    }
    property Process _hyprAccentProcess: Process {
        id: hyprAccentProcess
        command: ["hyprctl", "-j", "getoption", "general:col.active_border"]
        stdout: StdioCollector {
            waitForEnd: true
            onStreamFinished: {
                const hex = root.parseBorderHex(text)
                if (hex) root.hyprlandAccent = hex
            }
        }
    }
    property Connections _hyprEvents: Connections {
        target: Hyprland
        function onRawEvent(event) {
            if (event.name === "configreloaded" && root.accentSetting === "hyprland") root.readHyprlandAccent()
        }
    }
    Component.onCompleted: if (accentSetting === "hyprland") readHyprlandAccent()
}
