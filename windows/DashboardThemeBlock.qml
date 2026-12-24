pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import qs.services

Card {
    id: root

    readonly property string activeThemeLabel: ThemeService.activeTheme === "" ? qsTr("No theme") : ThemeService.activeDisplayName || ThemeService.activeTheme
    readonly property int backgroundPageSize: 4
    readonly property int backgroundPageCount: Math.max(1, Math.ceil(ThemeService.backgroundList.length / root.backgroundPageSize))
    readonly property var backgroundEntries: ThemeService.backgroundList
    readonly property var backgroundPageItems: root.backgroundEntries.slice(root.backgroundPage * root.backgroundPageSize, root.backgroundPage * root.backgroundPageSize + root.backgroundPageSize)

    property int backgroundPage: 0

    clickable: true
    accessibleName: qsTr("Open theme settings")

    onClicked: DashboardService.openSettings("theme")
    onBackgroundEntriesChanged: {
        const current = root.backgroundEntries.findIndex(entry => entry.name === ThemeService.currentBackgroundName);
        root.backgroundPage = Math.max(0, Math.floor(current / root.backgroundPageSize));
    }

    ColumnLayout {
        Layout.fillWidth: true

        spacing: Globals.listSpacing

        Caption {
            id: idThemeCaption

            Layout.fillWidth: true

            text: qsTr("Theme")
        }

        UiText {
            Layout.fillWidth: true

            elide: Text.ElideRight
            text: root.activeThemeLabel
            font.weight: Font.DemiBold
        }

        RowLayout {
            id: idThemeSwatches

            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: Globals.uiDisplaySize

            spacing: Globals.fieldPadding

            Repeater {
                id: idThemeSwatchRepeater

                model: Colors.themeSwatches

                delegate: Rectangle {
                    id: idThemeSwatch

                    Layout.fillWidth: true
                    Layout.fillHeight: true
                    Layout.preferredWidth: 1

                    required property color modelData

                    radius: Globals.pillRadius
                    color: idThemeSwatch.modelData
                    border.width: Globals.hairlineHeight
                    border.color: Colors.border
                }
            }
        }

        RowLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false

            visible: ThemeService.backgroundList.length > 0
            spacing: Globals.fieldPadding

            Caption {
                Layout.fillWidth: true

                text: qsTr("Background")
            }

            IconButton {
                visible: root.backgroundPageCount > 1
                enabled: root.backgroundPage > 0
                glyph: Icons.chevronLeft
                glyphSize: Globals.uiCaptionSize
                restColor: Colors.textSubtle
                accessibleName: qsTr("Previous backgrounds")
                opacity: root.backgroundPage > 0 ? 1 : 0.4
                onClicked: root.stepBackgroundPage(-1)
            }

            HintText {
                visible: root.backgroundPageCount > 1
                text: (root.backgroundPage + 1) + qsTr("/") + root.backgroundPageCount
            }

            IconButton {
                visible: root.backgroundPageCount > 1
                enabled: root.backgroundPage < root.backgroundPageCount - 1
                glyph: Icons.chevronRight
                glyphSize: Globals.uiCaptionSize
                restColor: Colors.textSubtle
                accessibleName: qsTr("Next backgrounds")
                opacity: root.backgroundPage < root.backgroundPageCount - 1 ? 1 : 0.4
                onClicked: root.stepBackgroundPage(1)
            }
        }

        GridLayout {
            Layout.fillWidth: true
            Layout.fillHeight: false
            Layout.preferredHeight: 2 * Globals.backgroundTileHeight + Globals.fieldPadding

            visible: ThemeService.backgroundList.length > 0
            columns: 2
            columnSpacing: Globals.fieldPadding
            rowSpacing: Globals.fieldPadding

            Repeater {
                model: root.backgroundPageItems

                delegate: BackgroundTile {
                    Layout.fillWidth: true
                    Layout.alignment: Qt.AlignTop
                    Layout.preferredHeight: Globals.backgroundTileHeight

                    required property var modelData

                    source: modelData.url
                    active: modelData.name === ThemeService.currentBackgroundName
                    accessibleName: modelData.name
                    onClicked: ThemeService.selectBackground(modelData.name)
                }
            }

            WheelHandler {
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: event => {
                    if (event.angleDelta.y < 0)
                        root.stepBackgroundPage(1);
                    else if (event.angleDelta.y > 0)
                        root.stepBackgroundPage(-1);
                }
            }
        }
    }

    function stepBackgroundPage(delta: int): void {
        root.backgroundPage = Math.max(0, Math.min(root.backgroundPageCount - 1, root.backgroundPage + delta));
    }
}
