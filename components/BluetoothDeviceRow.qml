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
        id: idDeviceGlyph

        Layout.preferredWidth: Globals.uiIconSize
        Layout.alignment: Qt.AlignVCenter

        horizontalAlignment: Text.AlignLeft
        text: root.device ? BluetoothService.glyphFor(root.device) : Icons.bluetooth
        size: Globals.uiIconSize
        color: root.deviceConnected ? Colors.accent : Colors.textSubtle
    }

    ColumnLayout {
        id: idDeviceLabels

        Layout.fillWidth: true
        Layout.minimumWidth: 0
        Layout.alignment: Qt.AlignVCenter
        Layout.topMargin: Globals.listRowVPadding
        Layout.bottomMargin: Globals.listRowVPadding

        spacing: 0

        Text {
            id: idDeviceName

            Layout.fillWidth: true
            Layout.minimumWidth: 0

            textFormat: Text.PlainText
            elide: Text.ElideRight
            text: root.deviceLabel
            color: Colors.text

            font {
                family: Globals.uiFontFamily
                pixelSize: Globals.uiBodySize
                weight: Font.Medium
            }
        }

        Text {
            id: idDeviceStatus

            Layout.fillWidth: true
            Layout.minimumWidth: 0

            textFormat: Text.PlainText
            elide: Text.ElideRight
            text: root.device ? BluetoothService.statusText(root.device) : ""
            color: root.deviceConnected ? Colors.accent : Colors.textSubtle

            font {
                family: Globals.uiFontFamily
                pixelSize: Globals.uiCaptionSize
                features: ({ "tnum": 1 })
            }
        }
    }

    PillButton {
        id: idDeviceAction

        Layout.alignment: Qt.AlignVCenter
        Layout.preferredWidth: root.actionWidth > 0 ? root.actionWidth : implicitWidth

        disabled: !root.actionEnabled
        highlighted: root.actionHighlighted
        highlightColor: root.actionColor
        text: root.actionText
        accessibleName: qsTr("%1 %2").arg(root.actionText).arg(root.deviceLabel)
        onClicked: root.activated()
    }
}
