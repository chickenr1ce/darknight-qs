pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell.Hyprland
import qs.config
import qs.components
import qs.services

// Each monitor owns a contiguous block of MonitorService.workspacesPerMonitor
// workspaces; the block starts at MonitorService.firstWorkspaceFor(monitorName).
PanelModule {
    id: root

    readonly property int firstWorkspaceId: MonitorService.firstWorkspaceFor(root.monitorName)

    moduleKey: "workspaces"
    primaryOnly: false

    // Own buttons handle clicks, so disable the parent glass pane.
    enableMouseArea: false
    horizontalPadding: 5

    RowLayout {
        id: idWorkspaceRow
        spacing: 0

        Repeater {
            model: MonitorService.workspacesPerMonitor

            delegate: Rectangle {
                id: idWorkspaceButton

                required property int index

                readonly property int workspaceId: root.firstWorkspaceId + index

                readonly property var workspace: Hyprland.workspaces.values.find(entry => entry.id === idWorkspaceButton.workspaceId) ?? null

                readonly property bool isActiveWorkspace: Hyprland.focusedWorkspace?.id === idWorkspaceButton.workspaceId
                    || Boolean(idWorkspaceButton.workspace?.active || idWorkspaceButton.workspace?.focused)
                    || Hyprland.monitors.values.some(monitor => monitor.name === root.monitorName && monitor.activeWorkspace?.id === idWorkspaceButton.workspaceId)

                readonly property bool isUrgentWorkspace: idWorkspaceButton.workspace?.urgent ?? false
                readonly property bool isHovered: idWorkspaceMouseArea.containsMouse
                readonly property bool isPressed: idWorkspaceMouseArea.pressed

                implicitWidth: idWorkspaceLabel.implicitWidth + 16
                implicitHeight: 20
                radius: Globals.radius
                color: (idWorkspaceButton.isActiveWorkspace || idWorkspaceButton.isHovered) ? Colors.backgroundSecondary : "transparent"
                scale: idPressScale.scale

                PressFeedback {
                    id: idPressFeedback

                    active: idWorkspaceButton.isHovered
                }

                PressScale {
                    id: idPressScale

                    pressed: idWorkspaceButton.isPressed
                    pressedScale: Globals.pressScalePill
                }

                BarText {
                    id: idWorkspaceLabel

                    anchors.centerIn: parent

                    text: idWorkspaceButton.workspace?.name ?? String(idWorkspaceButton.workspaceId)
                    color: idWorkspaceButton.isUrgentWorkspace ? Colors.red : idWorkspaceButton.isHovered ? Colors.text : idWorkspaceButton.isActiveWorkspace ? Colors.accent : Colors.textFaint
                }

                MouseArea {
                    id: idWorkspaceMouseArea

                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton

                    // Hyprland ≥0.56 evaluates IPC as Lua; services/HyprlandDispatch.qml builds the payload.
                    onClicked: HyprlandDispatch.focusWorkspace(idWorkspaceButton.workspaceId)
                }
            }
        }
    }
}
