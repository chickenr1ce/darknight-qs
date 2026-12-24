import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components
import qs.services

PanelModule {
    id: root

    moduleKey: "power"
    service: PowerService

    onClicked: root.togglePanel()

    BarText {
        Layout.alignment: Qt.AlignCenter

        text: SystemInfo.distroGlyph
        font.family: Globals.iconFontFamily
    }
}
