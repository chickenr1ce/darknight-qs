pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import qs.components
import qs.config
import qs.services

ColumnLayout {
    id: root

    property string activeKey: ""
    property var sectionItems: []

    readonly property var sections: root.sectionItems.slice().sort((a, b) => a.title.localeCompare(b.title))
    readonly property string query: idSettingsSearch.text.trim()
    readonly property var visibleSections: root.sections.filter(section => root.sectionMatches(section))
    readonly property var currentSection: root.visibleSections.find(section => section.key === root.activeKey) ?? root.visibleSections[0] ?? null
    readonly property bool hasSection: !(root.currentSection === null)
    readonly property string currentKey: root.hasSection ? root.currentSection.key : ""
    readonly property bool searching: !(root.query === "")
    readonly property bool titleMatched: root.hasSection && root.searching && SettingsFilter.matches(root.query, root.currentSection.title)
    readonly property string bodyFilter: root.titleMatched ? "" : root.query
    readonly property bool noMatch: root.searching && root.visibleSections.length === 0
    // Tallest the card gets: title, its gap, and the capped body inside the padding.
    readonly property real railMaxHeight: idSettingsSectionTitle.implicitHeight + Globals.spacing / 2
        + Globals.listSpacing + Globals.settingsBodyMaxHeight + 2 * Globals.cardPadding

    spacing: Globals.spacing

    readonly property list<Component> sectionTypes: [
        Component { AppsSettingsView {} },
        Component { AudioSettingsView {} },
        Component { BluetoothSettingsView {} },
        Component { CalendarSettingsView {} },
        Component { CavaSettingsView {} },
        Component { DashboardSettingsView {} },
        Component { FontsSettingsView {} },
        Component { KeyboardSettingsView {} },
        Component { LayoutSettingsView {} },
        Component { MediaSettingsView {} },
        Component { MonitorSettingsView {} },
        Component { MotionSettingsView {} },
        Component { NotificationSettingsView {} },
        Component { ThemeSettingsView {} },
        Component { ThemedAppsSettingsView {} },
        Component { WeatherSettingsView {} }
    ]

    // Opening Settings (switching to the tab, or reopening the dashboard on it)
    // focuses the search field so typing searches right away.
    onVisibleChanged: {
        if (root.visible)
            root.focusSearch();
    }

    Connections {
        id: idSettingsTarget

        target: SettingsService

        function onTargetSectionChanged(): void {
            root.activeKey = SettingsService.targetSection;
        }
    }

    Connections {
        id: idSettingsDashboardWatch

        target: DashboardService

        function onDashboardVisibleChanged(): void {
            if (DashboardService.dashboardVisible && DashboardService.activeTab === "settings")
                root.focusSearch();
        }
    }

    Binding {
        id: idSettingsKeys

        target: SettingsService
        property: "sectionKeys"
        value: root.sections.map(section => section.key)
    }

    function sectionMatches(section): bool {
        return SettingsFilter.sectionMatches(root.query, section.title, section.labels);
    }

    function addSection(section): void {
        root.sectionItems = root.sectionItems.concat([section]);
    }

    // Selects any earlier query, so the first keystroke replaces it.
    function focusSearch(): void {
        if (DashboardService.activeTab !== "settings")
            return;
        Qt.callLater(() => {
            idSettingsSearch.forceActiveFocus();
            idSettingsSearch.selectAll();
        });
    }

    Rectangle {
        id: idSearchField

        Layout.fillWidth: true
        Layout.preferredHeight: idSettingsSearch.implicitHeight + 2 * Globals.fieldPadding

        radius: Globals.pillRadius
        color: Colors.cardSecondary
        border.width: Globals.hairlineHeight
        border.color: idSettingsSearch.activeFocus ? Colors.accent : Colors.border

        TextInput {
            id: idSettingsSearch

            anchors.fill: parent
            anchors.margins: Globals.fieldPadding

            clip: true
            color: Colors.text
            selectByMouse: true

            font {
                family: Globals.uiFontFamily
                pixelSize: Globals.uiBodySize
            }

            Text {
                anchors.fill: parent

                verticalAlignment: Text.AlignVCenter
                visible: idSettingsSearch.text === "" && !idSettingsSearch.activeFocus

                textFormat: Text.PlainText
                elide: Text.ElideRight
                text: qsTr("Search settings…")
                color: Colors.textSubtle

                font {
                    family: Globals.uiFontFamily
                    pixelSize: Globals.uiBodySize
                }
            }
        }
    }

    RowLayout {
        id: idSettingsBody

        Layout.fillWidth: true

        spacing: Globals.rowSpacing

        // The rail scrolls once the section list outgrows the card's tallest
        // height, so a long list cannot push the panel past its max height.
        Item {
            id: idSettingsRailSlot

            Layout.preferredWidth: Globals.settingsSidebarWidth
            Layout.minimumWidth: Globals.settingsSidebarWidth
            Layout.maximumWidth: Globals.settingsSidebarWidth
            Layout.fillHeight: true
            Layout.preferredHeight: Math.min(idSettingsRail.implicitHeight, root.railMaxHeight)

            Flickable {
                id: idSettingsRailScroll

                anchors.fill: parent

                contentWidth: width
                contentHeight: idSettingsRail.implicitHeight
                clip: true
                interactive: contentHeight > height
                boundsBehavior: Flickable.StopAtBounds
                Controls.ScrollBar.vertical: ScrollBar { id: idSettingsRailScrollBar }

                function reveal(item: Item): void {
                    const top = item.y;
                    const bottom = item.y + item.height;
                    if (top < contentY)
                        contentY = top;
                    else if (bottom > contentY + height)
                        contentY = bottom - height;
                }

                ColumnLayout {
                    id: idSettingsRail

                    width: idSettingsRailScroll.width
                        - (idSettingsRailScroll.interactive ? Globals.scrollbarWidth + Globals.scrollbarGutter : 0)
                    spacing: Globals.listSpacing

                    Repeater {
                        id: idSettingsNav

                        model: root.visibleSections

                        delegate: NavItem {
                            id: idSettingsNavItem

                            Layout.fillWidth: true

                            required property var modelData

                            text: modelData.title
                            active: root.hasSection && modelData.key === root.currentSection.key
                            disabled: modelData.comingSoon
                            onClicked: SettingsService.requestSection(modelData.key)
                            onActiveChanged: if (idSettingsNavItem.active)
                                Qt.callLater(() => idSettingsRailScroll.reveal(idSettingsNavItem))
                        }
                    }
                }
            }

            SmoothWheel {
                id: idSettingsRailSmoothWheel

                flickable: idSettingsRailScroll
            }
        }

        Card {
            id: idSettingsCard

            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: 0

            Text {
                id: idSettingsSectionTitle

                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.bottomMargin: Globals.spacing / 2

                visible: root.hasSection

                textFormat: Text.PlainText
                elide: Text.ElideRight
                text: root.hasSection ? root.currentSection.title : ""
                color: Colors.text

                font {
                    family: Globals.uiFontFamily
                    pixelSize: Globals.uiTitleSize
                    weight: Font.DemiBold
                }
            }

            Item {
                id: idSettingsBodySlot

                Layout.fillWidth: true
                Layout.fillHeight: true
                Layout.minimumWidth: 0
                Layout.preferredHeight: Math.min(idSettingsScroll.contentHeight, Globals.settingsBodyMaxHeight)

                Flickable {
                    id: idSettingsScroll

                    anchors.fill: parent

                    contentWidth: width
                    contentHeight: idSettingsSectionBody.implicitHeight
                    clip: true
                    interactive: contentHeight > height
                    boundsBehavior: Flickable.StopAtBounds
                    Controls.ScrollBar.vertical: ScrollBar { id: idSettingsScrollBar }

                    ColumnLayout {
                        id: idSettingsSectionBody

                        width: idSettingsScroll.width - Globals.scrollbarWidth - Globals.scrollbarGutter
                        spacing: Globals.spacing

                        Repeater {
                            id: idSectionRepeater

                            model: root.sectionTypes

                            delegate: Loader {
                                id: idSectionLoader

                                Layout.fillWidth: true

                                required property Component modelData

                                visible: idSectionLoader.item !== null && idSectionLoader.item.key === root.currentKey
                                sourceComponent: idSectionLoader.modelData
                                onLoaded: root.addSection(idSectionLoader.item)

                                Binding {
                                    id: idSectionFilter

                                    target: idSectionLoader.item
                                    property: "filter"
                                    value: root.bodyFilter
                                }
                            }
                        }

                        Text {
                            id: idComingSoonNote

                            Layout.fillWidth: true

                            visible: root.hasSection && root.currentSection.comingSoon

                            textFormat: Text.PlainText
                            text: qsTr("Coming soon")
                            color: Colors.textSubtle

                            font {
                                family: Globals.uiFontFamily
                                pixelSize: Globals.uiBodySize
                            }
                        }

                        Text {
                            id: idNoMatchNote

                            Layout.fillWidth: true

                            visible: root.noMatch

                            textFormat: Text.PlainText
                            text: qsTr("No match")
                            color: Colors.textSubtle

                            font {
                                family: Globals.uiFontFamily
                                pixelSize: Globals.uiBodySize
                            }
                        }
                    }
                }

                SmoothWheel {
                    id: idSettingsSmoothWheel

                    flickable: idSettingsScroll
                }
            }
        }
    }
}
