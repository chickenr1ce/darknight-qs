pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import qs.services

RowLayout {
    id: root

    spacing: Globals.rowSpacing

    Repeater {
        model: DashboardService.tabs

        delegate: Item {
            id: idTab

            Layout.fillWidth: true

            required property var modelData

            readonly property bool isActive: idTab.modelData.key === DashboardService.activeTab
            readonly property bool hovered: idTabMouse.containsMouse && !idTab.isActive

            implicitHeight: idTabColumn.implicitHeight

            Accessible.role: Accessible.Button
            Accessible.name: idTab.modelData.title

            ColumnLayout {
                id: idTabColumn

                anchors {
                    left: parent.left
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                }

                spacing: Globals.dayCellGap

                UiText {
                    Layout.fillWidth: true

                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: idTab.modelData.title
                    color: idTab.isActive || idTab.hovered ? Colors.text : Colors.textSubtle
                    font.weight: idTab.isActive ? Font.DemiBold : Font.Normal
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Globals.armedEdgeWidth

                    opacity: idTab.isActive ? 1 : 0
                    radius: Globals.armedEdgeWidth / 2
                    color: Colors.accent
                }
            }

            MouseArea {
                id: idTabMouse

                anchors.fill: parent

                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: DashboardService.selectTab(idTab.modelData.key)
            }
        }
    }
}
