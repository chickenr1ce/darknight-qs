pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import qs.services

Column {
    id: root

    property bool editing: true

    readonly property string zoneDraft: idZoneInput.text.trim()
    readonly property var zoneMatches: {
        const words = text => text.toLowerCase().replace(/_/g, " ");
        const query = words(root.zoneDraft);
        return CalendarService.ianaZones
            .filter(zone => !CalendarService.worldZones.includes(zone))
            .filter(zone => query === "" ? CalendarService.commonZones.includes(zone) : words(zone).includes(query))
            .slice(0, CalendarService.maxZones);
    }
    readonly property bool listFull: CalendarService.worldZones.length >= CalendarService.maxZones
    readonly property bool canAddDraft: root.zoneDraft !== "" && root.zoneMatches.length === 0 && !root.listFull
        && !CalendarService.worldZones.includes(root.zoneDraft) && CalendarService.isValidZoneName(root.zoneDraft)

    spacing: Globals.listSpacing

    Repeater {
        model: CalendarService.worldZones

        RowLayout {
            required property string modelData

            width: root.width

            spacing: Globals.rowSpacing

            UiText {
                Layout.fillWidth: true

                elide: Text.ElideRight
                text: CalendarService.zoneTitle(modelData)
            }

            UiText {
                text: CalendarService.zoneTime(modelData)
                color: Colors.textSubtle
                font.weight: Font.Medium
            }

            IconButton {
                visible: root.editing
                accessibleName: qsTr("Remove zone")
                onClicked: CalendarService.removeZone(modelData)
            }
        }
    }

    RowLayout {
        width: root.width

        visible: root.editing && !root.listFull
        spacing: Globals.rowSpacing

        InputField {
            id: idZoneInput

            Layout.fillWidth: true

            placeholder: qsTr("Search zones…")
            onAccepted: root.addFirstZoneMatch()
        }

        PillButton {
            visible: root.zoneMatches.length > 0
            text: root.zoneMatches.length > 0 ? CalendarService.zoneLabel(root.zoneMatches[0]) : ""
            onClicked: root.addFirstZoneMatch()
        }

        PillButton {
            visible: root.canAddDraft
            text: qsTr("Add %1").arg(CalendarService.zoneLabel(root.zoneDraft))
            onClicked: root.addZoneMatch(root.zoneDraft)
        }

        HintText {
            visible: root.zoneDraft !== "" && root.zoneMatches.length === 0 && !root.canAddDraft
            text: qsTr("No match")
        }
    }

    HintText {
        width: root.width

        visible: root.editing && root.listFull
        text: qsTr("Zone list full (%1)").arg(CalendarService.maxZones)
    }

    function focusInput(): void {
        Qt.callLater(() => {
            if (idZoneInput.visible)
                idZoneInput.focusInput();
        });
    }

    function addZoneMatch(iana: string): void {
        CalendarService.addZone(iana);
        idZoneInput.input.clear();
    }

    function addFirstZoneMatch(): void {
        if (root.zoneMatches.length > 0)
            root.addZoneMatch(root.zoneMatches[0]);
        else if (root.canAddDraft)
            root.addZoneMatch(root.zoneDraft);
    }
}
