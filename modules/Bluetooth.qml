import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.config
import qs.components
import qs.services

ModuleBox {
    id: root

    property string monitorName: ""
    property ShellScreen triggerScreen: null

    readonly property string deviceText: BluetoothService.showDeviceName ? BluetoothService.barLabel : ""

    visible: BarVisibilityService.isVisible("bluetooth") && Globals.onPrimaryMonitor(root.monitorName)

    minWidth: 2 * root.horizontalPadding + Math.max(idBluetoothGlyphMetrics.advanceWidth, idBluetoothOffMetrics.advanceWidth, idBluetoothConnectMetrics.advanceWidth)
    maxWidth: Globals.bluetoothLabelMaxWidth

    onClicked: mouse => {
        if (mouse.button === Qt.RightButton || mouse.button === Qt.MiddleButton)
            BluetoothService.toggleEnabled();
        else
            idBluetoothTrigger.toggle();
    }

    TextMetrics {
        id: idBluetoothGlyphMetrics

        font.family: Globals.iconFontFamily
        font.pixelSize: Globals.fontPixelSize
        text: Icons.bluetooth
    }

    TextMetrics {
        id: idBluetoothOffMetrics

        font.family: Globals.iconFontFamily
        font.pixelSize: Globals.fontPixelSize
        text: Icons.bluetoothOff
    }

    TextMetrics {
        id: idBluetoothConnectMetrics

        font.family: Globals.iconFontFamily
        font.pixelSize: Globals.fontPixelSize
        text: Icons.bluetoothConnect
    }

    Icon {
        id: idBluetoothGlyph

        Layout.alignment: Qt.AlignVCenter

        text: BluetoothService.barGlyph
        size: Globals.fontPixelSize
        color: BluetoothService.enabled ? Colors.accent : Colors.textSecondary
    }

    Text {
        id: idBluetoothLabel

        Layout.fillWidth: true
        Layout.minimumWidth: 0
        Layout.alignment: Qt.AlignVCenter

        visible: root.deviceText !== ""
        textFormat: Text.PlainText
        elide: Text.ElideRight
        text: root.deviceText
        color: Colors.accent

        font {
            family: Globals.fontFamily
            pixelSize: Globals.fontPixelSize
            weight: Font.DemiBold
        }
    }

    PanelTrigger {
        id: idBluetoothTrigger

        anchor: BluetoothService.barAnchor
        panelState: BluetoothService.panelState
        trigger: root
        triggerScreen: root.triggerScreen
        active: root.visible
    }
}
