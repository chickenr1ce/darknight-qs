import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components
import qs.services

PanelModule {
    id: root

    moduleKey: "bluetooth"
    service: BluetoothService
    reservedGlyphs: [Icons.bluetooth, Icons.bluetoothOff, Icons.bluetoothConnect]
    maxWidth: Globals.bluetoothLabelMaxWidth

    onClicked: mouse => mouse.button === Qt.LeftButton ? root.togglePanel() : BluetoothService.toggleEnabled()

    Icon {
        text: BluetoothService.barGlyph
        size: Globals.fontPixelSize
        color: BluetoothService.enabled ? Colors.accent : Colors.textSecondary
    }

    BarText {
        Layout.fillWidth: true

        visible: text !== ""
        elide: Text.ElideRight
        text: BluetoothService.showDeviceName ? BluetoothService.barLabel : ""
    }
}
