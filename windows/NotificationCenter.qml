pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.components
import qs.config
import qs.services

PanelShell {
    id: root

    property var expandedGroups: ({})
    property string pendingScrollApp: ""

    panel: NotificationServer.panelState
    geometryName: "center.panel"

    function toggleGroup(appName: string) {
        const expanding = !root.expandedGroups[appName];
        root.expandedGroups = Object.assign({}, root.expandedGroups, { [appName]: expanding });
        if (expanding) {
            root.pendingScrollApp = appName;
            idExpandScrollTimer.restart();
        }
    }

    function ensureGroupVisible(appName: string) {
        root.pendingScrollApp = "";
        if (appName === "" || root.expandedGroups[appName] !== true)
            return;
        const index = NotificationServer.groups.findIndex(group => group.appName === appName);
        if (index < 0)
            return;
        const delegate = idGroupsRepeater.itemAt(index);
        const viewHeight = idGroupsScroll.flickable.height;
        if (!delegate || !(viewHeight > 0))
            return;
        // qmllint disable missing-property
        const finalHeight = delegate.expandedTargetHeight;
        const bottom = delegate.y + finalHeight;
        const finalContent = idGroupsScroll.flickable.contentHeight - delegate.height + finalHeight;
        const maxY = Math.max(0, finalContent - viewHeight);
        let destination = idGroupsScroll.flickable.contentY;
        if (bottom > destination + viewHeight)
            destination = bottom - viewHeight;
        if (delegate.y < destination)
            destination = delegate.y;
        idGroupsScroll.wheel.stop();
        idScrollAnimator.to = Math.max(0, Math.min(destination, maxY));
        idScrollAnimator.restart();
    }

    readonly property int groupsScrollMax: Math.max(Globals.bodyScrollMin,
        Globals.centerMaxHeight - 2 * Globals.panelPadding - idCenterHeader.implicitHeight - Globals.spacing)

    PanelHeader {
        id: idCenterHeader

        title: qsTr("Notifications")
        badgeCount: NotificationServer.unreadCount
        showBadge: true

        PillButton {
            quiet: true
            text: qsTr("DND")
            highlighted: NotificationServer.dndEnabled
            onClicked: NotificationServer.toggleDnd()
        }

        PillButton {
            quiet: true
            disabled: NotificationServer.unreadCount === 0
            text: qsTr("Clear All")
            onClicked: NotificationServer.dismissAll()
        }
    }

    UiText {
        Layout.fillWidth: true
        Layout.preferredHeight: Globals.px(60)

        visible: NotificationServer.notifications.count === 0
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter

        text: qsTr("No notifications")
        color: Colors.textSubtle
    }

    Timer {
        id: idExpandScrollTimer

        interval: 0
        repeat: false
        onTriggered: root.ensureGroupVisible(root.pendingScrollApp)
    }

    NumberAnimation {
        id: idScrollAnimator

        target: idGroupsScroll.flickable
        property: "contentY"
        duration: Globals.reducedMotion ? 0 : Globals.centerOpenMs
        easing.type: Easing.OutCubic
    }

    ScrollArea {
        id: idGroupsScroll

        Layout.fillWidth: true
        Layout.fillHeight: true
        Layout.maximumHeight: root.groupsScrollMax

        visible: NotificationServer.notifications.count > 0
        maxHeight: root.groupsScrollMax
        onWheelStarted: idScrollAnimator.stop()

        Column {
            id: idGroupsColumn

            width: idGroupsScroll.bodyWidth

            spacing: Globals.rowSpacing

            Repeater {
                id: idGroupsRepeater

                // Matched by app, so a dismissal updates its group instead of
                // rebuilding every row, which would make the scroll bar jump.
                model: ScriptModel {
                    values: NotificationServer.groups
                    objectProp: "appName"
                }

                delegate: NotificationGroup {
                    required property var modelData

                    appName: modelData.appName
                    notifications: modelData.notifications
                    expanded: root.expandedGroups[modelData.appName] === true
                    onToggleRequested: root.toggleGroup(modelData.appName)
                }
            }
        }
    }
}
