import QtQuick
import QtQuick.Layouts
import qs.components
import qs.services

PanelModule {
    id: root

    moduleKey: "clock"
    service: CalendarService
    primaryOnly: false

    onClicked: root.togglePanel()

    BarText {
        Layout.alignment: Qt.AlignCenter

        text: Qt.formatDateTime(CalendarService.now, "dd.MM HH:mm")
    }
}
