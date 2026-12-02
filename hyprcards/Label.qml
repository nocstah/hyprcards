import QtQuick

// Plain-text themed label. Always uses Text.PlainText so window titles,
// card names and external template labels cannot inject markup.
Text {
    property var theme: null
    textFormat: Text.PlainText
    color: theme ? theme.popupText : "#e6e9ef"
    font.family: theme ? theme.fontFamily : "monospace"
    font.pixelSize: theme ? theme.fontBody : 12
    wrapMode: Text.Wrap
    Accessible.role: Accessible.StaticText
    Accessible.name: text
}
