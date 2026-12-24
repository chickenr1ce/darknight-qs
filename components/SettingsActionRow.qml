pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config

RowLayout {
    id: root

    property string label: ""
    property string hint: ""
    property string actionText: ""
    property bool disabled: false

    signal triggered()

    spacing: Globals.rowSpacing

    ColumnLayout {
        Layout.fillWidth: true
        Layout.minimumWidth: 0

        spacing: 0

        UiText {
            Layout.fillWidth: true

            elide: Text.ElideRight
            text: root.label
        }

        HintText {
            Layout.fillWidth: true

            elide: Text.ElideRight
            text: root.hint
        }
    }

    PillButton {
        text: root.actionText
        accessibleName: root.label
        disabled: root.disabled
        onClicked: root.triggered()
    }
}
