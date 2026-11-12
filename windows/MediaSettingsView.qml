pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import qs.services

ColumnLayout {
    id: root

    property string filter: ""

    readonly property bool appsRelevant: SettingsFilter.matches(root.filter, qsTr("Player"))
        || SettingsFilter.matches(root.filter, qsTr("Apps"))
    readonly property bool preferredRelevant: root.appsRelevant
        || SettingsFilter.matches(root.filter, qsTr("Preferred player"))
    readonly property var preferredChoices: MprisPlayers.seenPlayers.filter(player => player.allowed)
    readonly property var preferredOptions: [qsTr("Auto")].concat(root.preferredChoices.map(player => player.label !== "" ? player.label : player.key))
    readonly property int preferredIndex: {
        const key = MprisPlayers.preferredKey;
        if (key === "")
            return 0;
        const index = root.preferredChoices.findIndex(player => player.key === key);
        return index === -1 ? 0 : index + 1;
    }

    spacing: Globals.spacing

    RowLayout {
        id: idPreferredRow

        Layout.fillWidth: true

        visible: root.preferredRelevant
        spacing: Globals.rowSpacing

        Text {
            id: idPreferredLabel

            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.alignment: Qt.AlignVCenter

            textFormat: Text.PlainText
            elide: Text.ElideRight
            text: qsTr("Preferred player")
            color: Colors.text

            font {
                family: Globals.uiFontFamily
                pixelSize: Globals.uiBodySize
            }
        }

        Dropdown {
            id: idPreferredDropdown

            Layout.alignment: Qt.AlignVCenter

            options: root.preferredOptions
            currentIndex: root.preferredIndex
            accessibleName: qsTr("Preferred player")
            onSelected: index => root.selectPreferred(index)
        }
    }

    Text {
        id: idPreferredHint

        Layout.fillWidth: true
        Layout.minimumWidth: 0

        visible: root.preferredRelevant
        textFormat: Text.PlainText
        wrapMode: Text.WordWrap
        text: qsTr("While the preferred app is open it owns the player, so other apps cannot take it over. Scrolling to another player holds until that player closes. Auto keeps whichever player you last picked.")
        color: Colors.textSubtle

        font {
            family: Globals.uiFontFamily
            pixelSize: Globals.uiCaptionSize
        }
    }

    Text {
        id: idMediaHint

        Layout.fillWidth: true

        visible: root.appsRelevant
        textFormat: Text.PlainText
        text: qsTr("Untick an app to keep it out of the dashboard player and the bar.")
        color: Colors.textSubtle

        font {
            family: Globals.uiFontFamily
            pixelSize: Globals.uiCaptionSize
        }
    }

    Repeater {
        id: idMediaApps

        model: MprisPlayers.seenPlayers

        delegate: SettingsToggleRow {
            id: idMediaAppRow

            Layout.fillWidth: true

            required property var modelData

            visible: root.appsRelevant || SettingsFilter.matches(root.filter, modelData.label)
            label: modelData.label !== "" ? modelData.label : modelData.key
            value: modelData.allowed
            onToggled: MprisPlayers.setAllowed(modelData.key, modelData.label, !modelData.allowed)
        }
    }

    Text {
        id: idMediaEmpty

        Layout.fillWidth: true

        visible: root.appsRelevant && MprisPlayers.seenPlayers.length === 0
        textFormat: Text.PlainText
        text: qsTr("No players seen yet. Start a media app and it shows up here.")
        color: Colors.textSubtle

        font {
            family: Globals.uiFontFamily
            pixelSize: Globals.uiCaptionSize
        }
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
