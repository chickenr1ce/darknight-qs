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
        id: idActionText

        Layout.fillWidth: true
        Layout.minimumWidth: 0

        spacing: 0

        Text {
            id: idActionLabel

            Layout.fillWidth: true
            Layout.minimumWidth: 0

            textFormat: Text.PlainText
            elide: Text.ElideRight
            text: root.label
            color: Colors.text

            font {
                family: Globals.uiFontFamily
                pixelSize: Globals.uiBodySize
            }
        }

        Text {
            id: idActionHint

            Layout.fillWidth: true
            Layout.minimumWidth: 0

            visible: root.hint !== ""
            textFormat: Text.PlainText
            elide: Text.ElideRight
            text: root.hint
            color: Colors.textSubtle

            font {
                family: Globals.uiFontFamily
                pixelSize: Globals.uiCaptionSize
            }
        }
    }

    PillButton {
        id: idActionButton

        Layout.alignment: Qt.AlignVCenter

        text: root.actionText
        accessibleName: root.label
        disabled: root.disabled
        onClicked: root.triggered()
    }
}
