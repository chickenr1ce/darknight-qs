pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import qs.services

PanelShell {
    id: root

    readonly property string monthLabel: Qt.formatDateTime(new Date(CalendarService.viewYear, CalendarService.viewMonth, 1), "MMMM yyyy")

    readonly property var agendaRows: CalendarService.selectedDayEvents
    readonly property bool agendaHasTimes: root.agendaRows.some(row => row.t && row.t.length > 0)

    readonly property int bodyScrollMax: Math.max(Globals.bodyScrollMin, Globals.centerMaxHeight - 2 * Globals.panelPadding - idCalendarHeader.implicitHeight - idWeekdayRow.implicitHeight - idMonthGrid.implicitHeight - 3 * Globals.spacing)

    property bool editingZones: false
    property bool showingSettings: false

    panel: CalendarService.panelState
    geometryName: "calendar.panel"

    PanelHeader {
        id: idCalendarHeader

        title: root.showingSettings ? qsTr("Calendars") : root.monthLabel
        showBadge: false

        IconButton {
            visible: !root.showingSettings
            glyph: Icons.chevronLeft
            accessibleName: qsTr("Previous month")
            onClicked: CalendarService.shiftMonth(-1)
        }

        PillButton {
            visible: !root.showingSettings
            text: qsTr("Today")
            onClicked: CalendarService.showToday()
        }

        IconButton {
            visible: !root.showingSettings
            glyph: Icons.chevronRight
            accessibleName: qsTr("Next month")
            onClicked: CalendarService.shiftMonth(1)
        }

        PillButton {
            visible: CalendarService.eventCalendars.length > 0 || root.showingSettings
            text: root.showingSettings ? qsTr("Done") : qsTr("Calendars")
            onClicked: root.showingSettings = !root.showingSettings
        }
    }

    RowLayout {
        id: idWeekdayRow

        Layout.fillWidth: true

        visible: !root.showingSettings
        spacing: Globals.dayCellGap

        Repeater {
            model: [qsTr("Mon"), qsTr("Tue"), qsTr("Wed"), qsTr("Thu"), qsTr("Fri"), qsTr("Sat"), qsTr("Sun")]

            UiText {
                Layout.fillWidth: true
                Layout.preferredWidth: 0

                required property string modelData

                horizontalAlignment: Text.AlignHCenter
                text: modelData
                color: Colors.textSubtle
                font.pixelSize: Globals.uiCaptionSize
                font.weight: Font.Medium
            }
        }
    }

    GridLayout {
        id: idMonthGrid

        Layout.fillWidth: true

        visible: !root.showingSettings
        columns: 7
        columnSpacing: Globals.dayCellGap
        rowSpacing: Globals.dayCellGap

        Repeater {
            model: CalendarService.monthCells

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredWidth: 0
                Layout.preferredHeight: Globals.dayCellHeight

                required property var modelData

                radius: Globals.pillRadius
                color: modelData.isSelected ? Colors.accent : (idDayMouseArea.containsMouse ? Colors.cardSecondary : "transparent")
                border.width: modelData.isToday ? Globals.hairlineHeight : 0
                border.color: Colors.accent

                UiText {
                    anchors.centerIn: parent

                    text: modelData.day
                    color: modelData.isSelected ? Colors.onAccent : (modelData.inMonth ? Colors.text : Colors.textSecondary)
                    font.weight: modelData.isToday ? Font.DemiBold : Font.Normal
                }

                Rectangle {
                    width: Globals.eventDotSize
                    height: Globals.eventDotSize
                    radius: Globals.eventDotSize / 2
                    visible: modelData.hasEvents
                    color: modelData.isSelected ? Colors.onAccent : Colors.warning

                    anchors {
                        horizontalCenter: parent.horizontalCenter
                        bottom: parent.bottom
                        bottomMargin: Globals.dayCellGap
                    }
                }

                MouseArea {
                    id: idDayMouseArea

                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: CalendarService.selectDay(modelData.iso)
                }
            }
        }
    }

    CalendarSettingsView {
        Layout.fillWidth: true

        showZones: false
        visible: root.showingSettings
    }

    ScrollArea {
        id: idBodyScroll

        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.maximumHeight: root.bodyScrollMax

        visible: !root.showingSettings
        maxHeight: root.bodyScrollMax

        Column {
            id: idBodyColumn

            width: idBodyScroll.bodyWidth

            spacing: Globals.spacing

            SectionLabel {
                width: idBodyColumn.width
                text: CalendarService.dateLabel(CalendarService.selectedIso)
            }

            SectionLabel {
                width: idBodyColumn.width

                visible: CalendarService.eventsStale
                text: CalendarService.staleLabel()
                color: Colors.warning
            }

            Column {
                id: idAgendaColumn

                width: idBodyColumn.width

                spacing: Globals.listSpacing

                Repeater {
                    model: root.agendaRows

                    RowLayout {
                        required property var modelData

                        width: idAgendaColumn.width

                        spacing: Globals.rowSpacing

                        UiText {
                            Layout.preferredWidth: Globals.agendaTimeWidth

                            visible: root.agendaHasTimes
                            text: modelData.t
                            color: Colors.textSubtle
                        }

                        UiText {
                            Layout.fillWidth: true

                            elide: Text.ElideRight
                            text: modelData.s
                        }
                    }
                }

                UiText {
                    width: idAgendaColumn.width

                    visible: CalendarService.selectedDayEvents.length === 0
                    text: qsTr("No events")
                    color: Colors.textSubtle
                }
            }

            Rectangle {
                id: idSectionDivider

                width: idBodyColumn.width
                height: Globals.hairlineHeight

                color: Colors.border
            }

            RowLayout {
                width: idBodyColumn.width

                spacing: Globals.rowSpacing

                SectionLabel {
                    Layout.fillWidth: true
                    text: qsTr("World clock")
                }

                PillButton {
                    text: root.editingZones ? qsTr("Done") : qsTr("Edit")
                    onClicked: {
                        root.editingZones = !root.editingZones;
                        if (root.editingZones)
                            idZoneEditor.focusInput();
                    }
                }
            }

            WorldClockEditor {
                id: idZoneEditor

                width: idBodyColumn.width
                editing: root.editingZones
            }
        }
    }

    RowLayout {
        Layout.alignment: Qt.AlignHCenter

        visible: !root.showingSettings && idBodyColumn.implicitHeight > root.bodyScrollMax + Globals.hairlineHeight
        spacing: 4

        HintText {
            text: qsTr("Scroll for more")
        }

        Icon {
            text: Icons.chevronDown
            size: Globals.uiCaptionSize
            color: Colors.textSubtle
        }
    }
}
