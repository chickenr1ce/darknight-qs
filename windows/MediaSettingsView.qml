pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import qs.services

SettingsSection {
    id: root

    readonly property bool appsRelevant: idPlayerSearch.shown || idAppsSearch.shown
    readonly property bool preferredRelevant: root.appsRelevant || idPreferredSearch.shown
    readonly property var preferredChoices: MprisPlayers.seenPlayers.filter(player => player.allowed)
    readonly property var preferredOptions: [qsTr("Auto")].concat(root.preferredChoices.map(player => player.label !== "" ? player.label : player.key))
    readonly property int preferredIndex: {
        const key = MprisPlayers.preferredKey;
        if (key === "")
            return 0;
        const index = root.preferredChoices.findIndex(player => player.key === key);
        return index === -1 ? 0 : index + 1;
    }

    key: "media"
    title: qsTr("Media")

    SettingsLabel {
        id: idPlayerSearch

        section: root
        text: qsTr("Player")
    }

    SettingsLabel {
        id: idAppsSearch

        section: root
        text: qsTr("Apps")
    }

    SettingsLabel {
        id: idPreferredSearch

        section: root
        text: qsTr("Preferred player")
    }

    RowLayout {
        Layout.fillWidth: true

        visible: root.preferredRelevant
        spacing: Globals.rowSpacing

        UiText {
            Layout.fillWidth: true

            elide: Text.ElideRight
            text: idPreferredSearch.text
        }

        Dropdown {
            options: root.preferredOptions
            currentIndex: root.preferredIndex
            accessibleName: idPreferredSearch.text
            onSelected: index => root.selectPreferred(index)
        }
    }

    HintText {
        Layout.fillWidth: true

        visible: root.preferredRelevant
        wrapMode: Text.WordWrap
        text: qsTr("While the preferred app is open it owns the player, so other apps cannot take it over. Scrolling to another player holds until that player closes. Auto keeps whichever player you last picked.")
    }

    HintText {
        Layout.fillWidth: true

        visible: root.appsRelevant
        text: qsTr("Untick an app to keep it out of the dashboard player and the bar.")
    }

    Repeater {
        model: MprisPlayers.seenPlayers

        delegate: SettingsToggleRow {
            id: idMediaAppRow

            Layout.fillWidth: true

            required property var modelData

            visible: root.appsRelevant || idMediaAppSearch.shown
            label: idMediaAppRow.modelData.label !== "" ? idMediaAppRow.modelData.label : idMediaAppRow.modelData.key
            value: idMediaAppRow.modelData.allowed
            onToggled: MprisPlayers.setAllowed(idMediaAppRow.modelData.key, idMediaAppRow.modelData.label, !idMediaAppRow.modelData.allowed)

            SettingsLabel {
                id: idMediaAppSearch

                section: root
                text: idMediaAppRow.modelData.label
            }
        }
    }

    HintText {
        Layout.fillWidth: true

        visible: root.appsRelevant && MprisPlayers.seenPlayers.length === 0
        text: qsTr("No players seen yet. Start a media app and it shows up here.")
    }

    function selectPreferred(index: int): void {
        if (index <= 0) {
            MprisPlayers.setPreferred("");
            return;
        }
        if (index - 1 < root.preferredChoices.length)
            MprisPlayers.setPreferred(root.preferredChoices[index - 1].key);
    }
}
