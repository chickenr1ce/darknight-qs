pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import qs.services

SettingsSection {
    id: root

    readonly property var primaryOptions: [qsTr("Auto")].concat(MonitorService.screenNames)
    readonly property int primaryIndex: {
        const override = Globals.primaryMonitorOverride;
        if (override === "")
            return 0;
        const index = MonitorService.screenNames.indexOf(override);
        return index === -1 ? 0 : index + 1;
    }
    readonly property bool primaryVisible: idPrimarySearch.shown || idScreensSearch.shown
    readonly property bool displaysRelevant: idDisplaysSearch.shown
    readonly property bool mirrorRelevant: root.displaysRelevant || idMirrorSearch.shown

    key: "monitors"
    title: qsTr("Monitors")

    SettingsLabel {
        id: idPrimarySearch

        section: root
        text: qsTr("Primary monitor")
    }

    SettingsLabel {
        id: idDisplaysSearch

        section: root
        text: qsTr("Displays")
    }

    SettingsLabel {
        id: idMirrorSearch

        section: root
        text: qsTr("Mirror")
    }

    SettingsLabel {
        id: idWorkspacesSearch

        section: root
        text: qsTr("Workspaces per monitor")
    }

    SettingsLabel {
        id: idScreensSearch

        section: root
        items: MonitorService.screenNames
    }

    RowLayout {
        id: idPrimaryRow

        Layout.fillWidth: true

        visible: root.primaryVisible
        spacing: Globals.rowSpacing

        Text {
            id: idPrimaryLabel

            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.alignment: Qt.AlignVCenter

            textFormat: Text.PlainText
            elide: Text.ElideRight
            text: idPrimarySearch.text
            color: Colors.text

            font {
                family: Globals.uiFontFamily
                pixelSize: Globals.uiBodySize
            }
        }

        Dropdown {
            id: idPrimaryDropdown

            Layout.alignment: Qt.AlignVCenter

            options: root.primaryOptions
            currentIndex: root.primaryIndex
            accessibleName: idPrimarySearch.text
            onSelected: index => root.selectPrimary(index)
        }
    }

    Text {
        id: idDisplaysHint

        Layout.fillWidth: true
        Layout.minimumWidth: 0

        visible: root.mirrorRelevant
        textFormat: Text.PlainText
        wrapMode: Text.WordWrap
        text: qsTr("Turn a display off to remove it from the layout, or back on to restore its mode and position. The last display stays on. Mirror shows one display on another; like on and off, it lasts until a reboot or config reload restores the configured layout.")
        color: Colors.textSubtle

        font {
            family: Globals.uiFontFamily
            pixelSize: Globals.uiCaptionSize
        }
    }

    Repeater {
        id: idMonitorToggles

        model: MonitorService.monitorNames

        delegate: SettingsToggleRow {
            id: idMonitorToggle

            Layout.fillWidth: true

            required property string modelData

            readonly property var row: MonitorService.rowState(idMonitorToggle.modelData)
            readonly property var monitor: idMonitorToggle.row?.monitor ?? null
            readonly property bool monitorRelevant: root.displaysRelevant
                || idMonitorNameSearch.shown
                || idMonitorModelSearch.shown
                || idMonitorDescriptionSearch.shown
            readonly property bool lastDisplay: idMonitorToggle.row?.lastDisplay ?? false

            visible: idMonitorToggle.monitorRelevant && idMonitorToggle.monitor !== null
            label: idMonitorToggle.modelData
            hint: idMonitorToggle.lastDisplay ? qsTr("Last display, stays on") : ((idMonitorToggle.monitor?.model ?? "") !== "" ? idMonitorToggle.monitor.model : (idMonitorToggle.monitor?.description ?? ""))
            value: !(idMonitorToggle.monitor?.disabled ?? true)
            locked: MonitorService.toggleBusy || idMonitorToggle.lastDisplay
            onToggled: MonitorService.setEnabled(idMonitorToggle.modelData, idMonitorToggle.monitor?.disabled ?? false)

            SettingsLabel {
                id: idMonitorNameSearch

                section: root
                text: idMonitorToggle.modelData
            }

            SettingsLabel {
                id: idMonitorModelSearch

                section: root
                text: idMonitorToggle.monitor?.model ?? ""
            }

            SettingsLabel {
                id: idMonitorDescriptionSearch

                section: root
                text: idMonitorToggle.monitor?.description ?? ""
            }
        }
    }

    Repeater {
        id: idMirrorRows

        model: MonitorService.monitorNames

        delegate: ColumnLayout {
            id: idMirrorRow

            Layout.fillWidth: true

            required property string modelData

            readonly property var row: MonitorService.rowState(idMirrorRow.modelData)
            readonly property var monitor: idMirrorRow.row?.monitor ?? null
            readonly property string mirroredBy: idMirrorRow.row?.mirroredBy ?? ""
            readonly property string source: idMirrorRow.monitor?.mirrorOf ?? ""
            readonly property var choices: [qsTr("Off")].concat(MonitorService.mirrorChoices(idMirrorRow.modelData))

            visible: MonitorService.multiMonitor && idMirrorRow.monitor !== null && !idMirrorRow.monitor.disabled
                && (root.mirrorRelevant || idMirrorNameSearch.shown)
            spacing: Globals.rowSpacing

            SettingsLabel {
                id: idMirrorNameSearch

                section: root
                text: idMirrorRow.modelData
            }

            RowLayout {
                id: idMirrorControls

                Layout.fillWidth: true

                spacing: Globals.rowSpacing

                Text {
                    id: idMirrorLabel

                    Layout.fillWidth: true
                    Layout.minimumWidth: 0
                    Layout.alignment: Qt.AlignVCenter

                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    text: qsTr("%1 shows").arg(idMirrorRow.modelData)
                    color: Colors.text

                    font {
                        family: Globals.uiFontFamily
                        pixelSize: Globals.uiBodySize
                    }
                }

                Dropdown {
                    id: idMirrorDropdown

                    Layout.alignment: Qt.AlignVCenter

                    enabled: !MonitorService.toggleBusy && idMirrorRow.mirroredBy === ""
                    options: idMirrorRow.choices
                    currentIndex: idMirrorRow.source === "" ? 0 : Math.max(0, idMirrorRow.choices.indexOf(idMirrorRow.source))
                    accessibleName: idMirrorLabel.text
                    onSelected: index => MonitorService.setMirror(idMirrorRow.modelData, index <= 0 ? "" : idMirrorRow.choices[index])
                }
            }

            Text {
                id: idMirrorHint

                Layout.fillWidth: true
                Layout.minimumWidth: 0

                visible: idMirrorRow.mirroredBy !== ""
                textFormat: Text.PlainText
                wrapMode: Text.WordWrap
                text: qsTr("Mirrored by %1").arg(idMirrorRow.mirroredBy)
                color: Colors.textSubtle

                font {
                    family: Globals.uiFontFamily
                    pixelSize: Globals.uiCaptionSize
                }
            }
        }
    }

    Text {
        id: idDisplaysEmpty

        Layout.fillWidth: true
        Layout.minimumWidth: 0

        visible: root.displaysRelevant && MonitorService.monitorsLoaded && MonitorService.monitors.length === 0
        textFormat: Text.PlainText
        wrapMode: Text.WordWrap
        text: qsTr("No displays detected")
        color: Colors.textSubtle

        font {
            family: Globals.uiFontFamily
            pixelSize: Globals.uiBodySize
        }
    }

    SettingsSliderRow {
        id: idWorkspacesRow

        Layout.fillWidth: true

        visible: idWorkspacesSearch.shown
        label: idWorkspacesSearch.text
        from: 1
        to: 20
        stepSize: 1
        value: MonitorService.workspacesPerMonitor
        onMoved: newValue => MonitorService.setWorkspacesPerMonitor(newValue)
    }

    function selectPrimary(index: int): void {
        if (index <= 0) {
            MonitorService.setPrimary("");
            return;
        }
        if (index - 1 < MonitorService.screenNames.length)
            MonitorService.setPrimary(MonitorService.screenNames[index - 1]);
    }
}
