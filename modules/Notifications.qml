import QtQuick
import QtQuick.Layouts
import qs.config
import qs.components
import qs.services

PanelModule {
    id: root

    readonly property bool hasUnread: NotificationServer.unreadCount > 0

    moduleKey: "notifications"
    service: NotificationServer
    reservedGlyphs: [Icons.bell, Icons.bellBadge, Icons.bellOffOutline]

    onClicked: mouse => mouse.button === Qt.LeftButton ? root.togglePanel() : NotificationServer.toggleDnd()

    BarText {
        Layout.alignment: Qt.AlignCenter

        text: NotificationServer.dndEnabled ? Icons.bellOffOutline : (root.hasUnread ? Icons.bellBadge : Icons.bell)
        color: NotificationServer.dndEnabled ? Colors.textSecondary : Colors.accent
        font.family: Globals.iconFontFamily
    }
}
