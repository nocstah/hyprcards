import QtQuick

// Bold caption label introducing a panel section, with extra topPadding to
// prevent clipped glyphs in monospace Nerd Fonts.
Text {
    id: root
    property var theme: null
    property color foreground: theme ? theme.popupText : "#e6e9ef"
    property string fontFamily: theme ? theme.fontFamily : "monospace"
    property real fontSize: theme ? theme.fontCaption : 11
    textFormat: Text.PlainText
    color: Qt.darker(foreground, 1.4)
    font.family: fontFamily
    font.pixelSize: fontSize
    font.bold: true
    topPadding: Math.ceil(fontSize * 0.15)
}
