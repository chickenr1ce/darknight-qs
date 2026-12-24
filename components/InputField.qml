import QtQuick
import qs.components
import qs.config

// Pill-shaped single-line text field with a muted placeholder. The TextInput is
// exposed as `input`.
Rectangle {
    id: root

    property alias input: idInput
    property alias text: idInput.text
    property string placeholder: ""
    // Keeps the placeholder until the first character instead of until focus.
    property bool holdPlaceholder: false

    signal accepted()
    signal editingFinished()
    // Every key before the field handles it; accept the event to swallow it.
    signal keyPressed(event: var)

    implicitHeight: idInput.implicitHeight + 2 * Globals.fieldPadding

    radius: Globals.pillRadius
    color: Colors.cardSecondary
    border.width: Globals.hairlineHeight
    border.color: idInput.activeFocus ? Colors.accent : Colors.border

    TextInput {
        id: idInput

        anchors.fill: parent
        anchors.margins: Globals.fieldPadding

        clip: true
        color: Colors.text
        selectByMouse: true

        font {
            family: Globals.uiFontFamily
            pixelSize: Globals.uiBodySize
        }

        onAccepted: root.accepted()
        onEditingFinished: root.editingFinished()
        Keys.onPressed: event => root.keyPressed(event)
    }

    UiText {
        anchors.fill: idInput

        verticalAlignment: Text.AlignVCenter
        visible: idInput.text === "" && (root.holdPlaceholder || !idInput.activeFocus)
        elide: Text.ElideRight
        text: root.placeholder
        color: Colors.textSubtle
    }

    function focusInput(): void {
        idInput.forceActiveFocus();
    }
}
