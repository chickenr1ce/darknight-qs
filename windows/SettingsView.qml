pragma ComponentBehavior: Bound

import QtQuick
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
    readonly property bool hasSection: root.currentSection !== null
    readonly property string currentKey: root.hasSection ? root.currentSection.key : ""
    readonly property bool searching: root.query !== ""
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
        target: SettingsService

        function onTargetSectionChanged(): void {
            root.activeKey = SettingsService.targetSection;
        }
    }

    Connections {
        target: DashboardService

        function onDashboardVisibleChanged(): void {
            if (DashboardService.dashboardVisible && DashboardService.activeTab === "settings")
                root.focusSearch();
        }
    }

    Binding {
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
            idSettingsSearch.focusInput();
            idSettingsSearch.input.selectAll();
        });
    }

    InputField {
        id: idSettingsSearch

        Layout.fillWidth: true

        placeholder: qsTr("Search settings…")
    }

    RowLayout {
        Layout.fillWidth: true

        spacing: Globals.rowSpacing

        // The rail scrolls once the section list outgrows the card's tallest
        // height, so a long list cannot push the panel past its max height.
        ScrollArea {
            id: idSettingsRailScroll

            Layout.preferredWidth: Globals.settingsSidebarWidth
            Layout.minimumWidth: Globals.settingsSidebarWidth
            Layout.maximumWidth: Globals.settingsSidebarWidth
            Layout.fillHeight: true

            maxHeight: root.railMaxHeight
            gutter: idSettingsRailScroll.flickable.interactive ? Globals.scrollbarWidth + Globals.scrollbarGutter : 0

            ColumnLayout {
                width: idSettingsRailScroll.bodyWidth
                spacing: Globals.listSpacing

                Repeater {
                    model: root.visibleSections

                    delegate: NavItem {
                        id: idSettingsNavItem

                        Layout.fillWidth: true

                        required property var modelData

                        text: idSettingsNavItem.modelData.title
                        active: idSettingsNavItem.modelData.key === root.currentKey
                        disabled: idSettingsNavItem.modelData.comingSoon
                        onClicked: SettingsService.requestSection(idSettingsNavItem.modelData.key)
                        onActiveChanged: {
                            if (idSettingsNavItem.active)
                                Qt.callLater(() => idSettingsRailScroll.reveal(idSettingsNavItem));
                        }
                    }
                }
            }
        }

        Card {
            Layout.fillWidth: true
            Layout.fillHeight: true
            Layout.preferredWidth: 0

            UiText {
                id: idSettingsSectionTitle

                Layout.fillWidth: true
                Layout.bottomMargin: Globals.spacing / 2

                visible: root.hasSection

                elide: Text.ElideRight
                text: root.hasSection ? root.currentSection.title : ""
                font.pixelSize: Globals.uiTitleSize
                font.weight: Font.DemiBold
            }

            ScrollArea {
                id: idSettingsScroll

                Layout.fillWidth: true
                Layout.fillHeight: true

                maxHeight: Globals.settingsBodyMaxHeight
                gutter: Globals.scrollbarWidth + Globals.scrollbarGutter

                ColumnLayout {
                    width: idSettingsScroll.bodyWidth
                    spacing: Globals.spacing

                    Repeater {
                        model: root.sectionTypes

                        delegate: Loader {
                            id: idSectionLoader

                            Layout.fillWidth: true

                            required property Component modelData

                            visible: idSectionLoader.item !== null && idSectionLoader.item.key === root.currentKey
                            sourceComponent: idSectionLoader.modelData
                            onLoaded: root.addSection(idSectionLoader.item)

                            Binding {
                                target: idSectionLoader.item
                                property: "filter"
                                value: root.bodyFilter
                            }
                        }
                    }

                    UiText {
                        Layout.fillWidth: true

                        visible: root.hasSection && root.currentSection.comingSoon

                        text: qsTr("Coming soon")
                        color: Colors.textSubtle
                    }

                    UiText {
                        Layout.fillWidth: true

                        visible: root.noMatch

                        text: qsTr("No match")
                        color: Colors.textSubtle
                    }
                }
            }
        }
    }
}
