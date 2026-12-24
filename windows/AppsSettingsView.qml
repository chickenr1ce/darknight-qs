pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.components
import qs.config
import qs.services

SettingsSection {
    id: root

    readonly property var hiddenApps: AppService.hiddenEntries

    readonly property bool appsRelevant: idHiddenSearch.shown || idLauncherSearch.shown

    readonly property bool terminalRelevant: idTerminalSearch.shown || idLauncherSearch.shown

    key: "apps"
    title: qsTr("Apps")

    SettingsLabel {
        id: idHiddenSearch

        section: root
        text: qsTr("Hidden")
    }

    SettingsLabel {
        id: idLauncherSearch

        section: root
        text: qsTr("Launcher")
    }

    SettingsLabel {
        id: idTerminalSearch

        section: root
        text: qsTr("Terminal")
    }

    SettingsTextRow {
        Layout.fillWidth: true

        label: idTerminalSearch.text
        hint: qsTr("Command the launcher opens Terminal apps and Run queries with, for example kitty -e.")
        value: AppService.terminalCommand
        visible: root.terminalRelevant
        onEdited: text => AppService.setTerminal(text)
    }

    HintText {
        Layout.fillWidth: true

        visible: root.appsRelevant && root.hiddenApps.length > 0
        wrapMode: Text.WordWrap
        text: qsTr("Hidden apps stay out of the Apps tab. Unhide one to bring it back.")
    }

    Repeater {
        model: root.hiddenApps

        delegate: RowLayout {
            id: idHiddenAppRow

            Layout.fillWidth: true

            required property var modelData

            visible: root.appsRelevant || idHiddenAppSearch.shown
            spacing: Globals.rowSpacing

            AppIcon {
                Layout.preferredWidth: Globals.appIconSize
                Layout.preferredHeight: Globals.appIconSize

                source: idHiddenAppRow.modelData.source
                name: idHiddenAppRow.modelData.name
            }

            UiText {
                Layout.fillWidth: true

                elide: Text.ElideRight
                text: idHiddenAppRow.modelData.name
            }

            PillButton {
                text: qsTr("Unhide")
                accessibleName: qsTr("Unhide %1").arg(idHiddenAppRow.modelData.name)
                onClicked: AppService.unhide(idHiddenAppRow.modelData.id)
            }

            SettingsLabel {
                id: idHiddenAppSearch

                section: root
                text: idHiddenAppRow.modelData.name
            }
        }
    }

    HintText {
        id: idAppsEmpty

        Layout.fillWidth: true

        visible: root.appsRelevant && root.hiddenApps.length === 0
        wrapMode: Text.WordWrap
        text: qsTr("No hidden apps. Right-click an app in the Apps tab to hide it.")
    }
}
