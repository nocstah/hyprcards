import QtQuick
import qs.Commons
import qs.Commons as Commons
import "../hyprcards" as Hyprcards

// Live-bound Omarchy theme adapter. Follows the Native Binding Rule: every
// color, font size, radius and spacing token stays live-bound to qs.Commons.
Hyprcards.DefaultTheme {
    id: root
    spacingScale: Style.effectiveSpacingScale
    fontBaseSize: Style.fontBaseSize
    cornerRadius: Style.cornerRadius
    fontFamily: Style.fontFamily

    background: Commons.Color.background
    popupBackground: Commons.Color.popups.background
    popupText: Commons.Color.popups.text
    popupBorder: Commons.Color.popups.border
    foreground: Commons.Color.foreground
    accent: Commons.Color.accent
    urgent: Commons.Color.urgent
    muted: Commons.Color.muted

    tooltipBackground: Commons.Color.tooltip.background
    tooltipText: Commons.Color.tooltip.text
    tooltipBorder: Commons.Color.tooltip.border

    fontHeading: Style.font.heading
    fontTitle: Style.font.title
    fontSubtitle: Style.font.subtitle
    fontBody: Style.font.body
    fontBodySmall: Style.font.bodySmall
    fontCaption: Style.font.caption

    optionSpacing: Style.spacing.md
    controlPaddingX: Style.spacing.controlPaddingX
    controlPaddingY: Style.spacing.controlPaddingY
    inputPaddingY: Style.spacing.inputPaddingY
    normalBorderWidth: Style.normalBorderWidth

    normalFill: Style.normalFill
    hoverFill: Style.hoverFill
    selectedFill: Style.selectedFill
    pressedFill: Style.pressedFill
    focusFill: Style.focusFillColor
    selectionFill: Style.selectionFill
    placeholderText: Qt.darker(Commons.Color.foreground, 1.6)

    function space(n) { return Style.space(n) }
    function duration(ms) { return Style.duration(ms) }
}
