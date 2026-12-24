pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import qs.services

PanelShell {
    id: root

    panel: CavaService.panelState
    geometryName: "cava.panel"

    PanelHeader {
        title: qsTr("Cava")
        showBadge: false
    }

    CavaSettingsView {
        Layout.fillWidth: true
    }
}
