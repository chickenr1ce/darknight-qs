import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.config
import qs.components
import qs.services

// Bar readout for the screen backlight. Without a screen backlight it shows the
// keyboard backlight instead, so keyboard-only machines still get a module.
ModuleBox {
    id: root

    property string monitorName: ""
    property ShellScreen triggerScreen: null

    visible: BarVisibilityService.isVisible("brightness") && Globals.onPrimaryMonitor(root.monitorName)
        && (BrightnessService.available || BrightnessService.kbdAvailable)

    readonly property bool showScreen: BrightnessService.screenAvailable
    readonly property real shownFraction: root.showScreen ? BrightnessService.fraction
        : (BrightnessService.kbdMax > 0 ? BrightnessService.kbdLevel / BrightnessService.kbdMax : 0)
    readonly property string percentText: Math.round(root.shownFraction * 100) + "%"

    onClicked: idBrightnessTrigger.toggle();

    onWheelMoved: wheel => {
        if (wheel.angleDelta.y === 0)
            return;
        const dir = wheel.angleDelta.y > 0 ? 1 : -1;
        if (root.showScreen)
            BrightnessService.step(dir);
        else
            BrightnessService.kbdStep(dir);
    }

    Row {
        id: idBrightnessLabel

        Layout.alignment: Qt.AlignCenter
        spacing: 4

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            text: Icons.brightness
            size: Globals.fontPixelSize
            color: Colors.accent
        }

        Text {
            anchors.verticalCenter: parent.verticalCenter

            textFormat: Text.PlainText
            text: root.percentText
            color: Colors.accent

            font {
                family: Globals.fontFamily
                pixelSize: Globals.fontPixelSize
                weight: Font.DemiBold
            }
        }
    }

    PanelTrigger {
        id: idBrightnessTrigger

        anchor: BrightnessService.barAnchor
        panelState: BrightnessService.panelState
        trigger: root
        triggerScreen: root.triggerScreen
        active: root.visible
    }
}
