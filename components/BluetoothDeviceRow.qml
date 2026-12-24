pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import qs.services

RowLayout {
    id: root

    property QtObject device: null
    property string actionText: root.device ? BluetoothService.actionText(root.device) : ""
    property bool actionEnabled: Boolean(root.device) && BluetoothService.transition(root.device) === ""
    property real actionWidth: 0
    property bool actionHighlighted: false
    property color actionColor: Colors.accent

    readonly property string deviceLabel: root.device ? BluetoothService.label(root.device) : ""
    readonly property bool deviceConnected: Boolean(root.device) && root.device.connected

    signal activated()

    spacing: Globals.rowSpacing

    Icon {
        Layout.preferredWidth: Globals.uiIconSize

        horizontalAlignment: Text.AlignLeft
        text: root.device ? BluetoothService.glyphFor(root.device) : Icons.bluetooth
        size: Globals.uiIconSize
        color: root.deviceConnected ? Colors.accent : Colors.textSubtle
    }

    ColumnLayout {
        Layout.fillWidth: true
        Layout.minimumWidth: 0
        Layout.topMargin: Globals.listRowVPadding
        Layout.bottomMargin: Globals.listRowVPadding

        spacing: 0

        UiText {
            Layout.fillWidth: true

            elide: Text.ElideRight
            text: root.deviceLabel
            font.weight: Font.Medium
        }

        UiText {
            Layout.fillWidth: true

            elide: Text.ElideRight
            text: root.device ? BluetoothService.statusText(root.device) : ""
            color: root.deviceConnected ? Colors.accent : Colors.textSubtle
            font.pixelSize: Globals.uiCaptionSize
            font.features: ({ "tnum": 1 })
        }
    }

    PillButton {
        Layout.preferredWidth: root.actionWidth > 0 ? root.actionWidth : implicitWidth

        disabled: !root.actionEnabled
        highlighted: root.actionHighlighted
        highlightColor: root.actionColor
        text: root.actionText
        accessibleName: qsTr("%1 %2").arg(root.actionText).arg(root.deviceLabel)
        onClicked: root.activated()
    }
}
