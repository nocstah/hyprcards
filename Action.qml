import QtQuick
import qs.Ui as Ui

Ui.Button {
    // Screen readers hear the target as well as the verb ("Preview Fade").
    // Ui.Button activates on Return, Enter and Space when focusable is true.
    property string accessibleName: text
    focusable: true
    opacity: enabled ? 1 : 0.45
    Accessible.role: Accessible.Button
    Accessible.name: accessibleName
    Accessible.description: tooltipText
    Accessible.onPressAction: if (enabled) clicked()
}
