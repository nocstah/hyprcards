import QtQuick

// Theme token contract for Hyprcards. Host adapters (OmarchyTheme, StandaloneTheme)
// override these properties with live bindings to the desktop theme or user config.
QtObject {
    id: root

    property bool dark: true
    property real spacingScale: 1.0
    property real fontBaseSize: 12
    property real cornerRadius: 6
    property string fontFamily: "monospace"

    property color background: dark ? "#181b20" : "#f7f5f0"
    property color popupBackground: dark ? "#1c2026" : "#faf8f3"
    property color popupText: dark ? "#e6e9ef" : "#242424"
    property color popupBorder: dark ? "#384152" : "#cbc6bc"
    property color foreground: dark ? "#e6e9ef" : "#242424"
    property color accent: dark ? "#89b4fa" : "#2255aa"
    property color urgent: dark ? "#ff453a" : "#d93025"
    property color muted: dark ? "#9ba6b5" : "#666666"

    property color tooltipBackground: dark ? "#111418" : "#242424"
    property color tooltipText: "#f3f5f8"
    property color tooltipBorder: dark ? "#454f63" : "#444444"

    property real fontHeading: Math.round(fontBaseSize * 1.25)
    property real fontTitle: Math.round(fontBaseSize * 1.12)
    property real fontSubtitle: fontBaseSize
    property real fontBody: fontBaseSize
    property real fontBodySmall: Math.max(9, Math.round(fontBaseSize * 0.9))
    property real fontCaption: Math.max(9, Math.round(fontBaseSize * 0.88))

    property real optionSpacing: space(6)
    property real controlPaddingX: space(10)
    property real controlPaddingY: space(5)
    property real inputPaddingY: space(6)
    property real normalBorderWidth: 1

    property color normalFill: Qt.rgba(foreground.r, foreground.g, foreground.b, 0.04)
    property color hoverFill: Qt.rgba(foreground.r, foreground.g, foreground.b, 0.10)
    property color selectedFill: Qt.rgba(accent.r, accent.g, accent.b, dark ? 0.22 : 0.16)
    property color pressedFill: Qt.rgba(foreground.r, foreground.g, foreground.b, 0.18)
    property color focusFill: hoverFill
    property color selectionFill: Qt.rgba(accent.r, accent.g, accent.b, 0.35)

    property color normalBorder: Qt.rgba(foreground.r, foreground.g, foreground.b, 0.28)
    property color hoverBorder: Qt.rgba(accent.r, accent.g, accent.b, 0.55)
    property color focusBorder: accent
    property color selectedBorder: Qt.rgba(accent.r, accent.g, accent.b, 0.65)
    property color urgentFill: Qt.rgba(urgent.r, urgent.g, urgent.b, 0.16)
    property color urgentBorder: Qt.rgba(urgent.r, urgent.g, urgent.b, 0.65)
    property color placeholderText: Qt.rgba(foreground.r, foreground.g, foreground.b, 0.52)
    property color secondaryText: Qt.rgba(popupText.r, popupText.g, popupText.b, 0.75)

    function space(n) { return Math.round(n * spacingScale) }
    function duration(ms) { return ms }
}
