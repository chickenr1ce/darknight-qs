pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.components
import qs.config
import qs.services

Item {
    id: root

    required property string appName
    required property var notifications // history entries

    property bool expanded: false
    property real relativeTimeNow: Date.now()

    signal toggleRequested()

    onExpandedChanged: {
        if (root.expanded)
            root.relativeTimeNow = Date.now();
    }

    readonly property int headerHeight: Globals.headerHeight
    readonly property bool hasCritical: root.notifications.some(entry => NotificationServer.isCritical(entry?.notification ?? null))
    readonly property color groupColor: root.hasCritical ? Colors.danger : Colors.appColor(root.appName)
    readonly property int expandedTargetHeight: root.headerHeight + idContentColumn.implicitHeight + Globals.rowSpacing

    implicitWidth: parent ? parent.width : 0
    implicitHeight: headerHeight
        + (expanded ? idContentColumn.implicitHeight + Globals.rowSpacing : 0)

    clip: true

    Behavior on implicitHeight {
        enabled: !Globals.reducedMotion
        NumberAnimation {
            duration: Globals.centerOpenMs
            easing.type: Easing.OutCubic
        }
    }

    Timer {
        interval: 60000
        repeat: true
        running: root.expanded
        onTriggered: root.relativeTimeNow = Date.now()
    }

    // Under the header controls so Clear keeps its clicks; toggles expansion only.
    MouseArea {
        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 4

        height: root.headerHeight - 8
        cursorShape: Qt.PointingHandCursor
        onClicked: root.toggleRequested()
    }

    TextMetrics {
        id: idAppCountMetrics

        font.family: Globals.uiFontFamily
        font.pixelSize: Globals.uiCaptionSize
        text: "88"
    }

    RowLayout {
        id: idHeaderRow

        spacing: Globals.rowSpacing

        // Explicit fractional margin, not a center anchor: (34-23)/2 must land
        // on 5.5, and the anchor rounds it down to 5 (measured live via IPC).
        anchors {
            top: parent.top
            left: parent.left
            right: parent.right
            topMargin: (root.headerHeight - idHeaderRow.implicitHeight) / 2
        }

        Rectangle {
            Layout.preferredWidth: Globals.appDotSize
            Layout.preferredHeight: Globals.appDotSize

            radius: Globals.appDotSize / 2
            color: root.groupColor

            Accessible.ignored: true
        }

        UiText {
            Layout.fillWidth: true

            verticalAlignment: Text.AlignVCenter
            elide: Text.ElideRight

            text: (root.appName || qsTr("Unknown")).toUpperCase()
            color: root.groupColor

            font {
                pixelSize: Globals.uiPillSize
                weight: Font.DemiBold
                letterSpacing: Globals.uiLetterSpacing
            }
        }

        UiText {
            id: idAppCount

            Layout.preferredWidth: Math.max(idAppCountMetrics.advanceWidth, idAppCount.implicitWidth)

            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter

            text: root.notifications.length
            color: Colors.textSubtle
            font.pixelSize: Globals.uiCaptionSize
            font.weight: Font.Medium
        }

        PillButton {
            Layout.preferredWidth: implicitWidth
            Layout.preferredHeight: implicitHeight

            visible: root.notifications.length > 0
            quiet: true
            text: qsTr("Clear")
            onClicked: NotificationServer.dismissGroup(root.appName)
        }

        Text {
            Layout.preferredWidth: Globals.px(14)

            textFormat: Text.PlainText
            verticalAlignment: Text.AlignVCenter

            text: root.expanded ? Icons.chevronDown : Icons.chevronRight
            color: Colors.textSubtle

            font {
                family: Globals.iconFontFamily
                pixelSize: Globals.uiCaptionSize
            }
        }
    }

    Column {
        id: idContentColumn

        anchors.top: parent.top
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.topMargin: root.headerHeight + 2

        spacing: 0
        visible: root.expanded

        Repeater {
            model: ScriptModel {
                values: root.notifications
                objectProp: "notification"
            }

            delegate: NotificationRow {
                required property var modelData
                required property int index

                entry: modelData
                appColor: Colors.appColor(root.appName)
                relativeTimeNow: root.relativeTimeNow
                showDivider: index < root.notifications.length - 1
            }
        }
    }
}
