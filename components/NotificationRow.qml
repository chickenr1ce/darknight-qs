pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
// Aliased: the bare name resolves to the C++ type, shadowing the singleton (docs/dev/qml-traps.md).
import Quickshell.Services.Notifications as Notif
import qs.components
import qs.config
import qs.services

Item {
    id: root

    required property var entry
    required property color appColor
    required property real relativeTimeNow

    property bool showDivider: true
    property bool replyExpanded: false

    readonly property Notif.Notification notification: root.entry?.notification ?? null
    readonly property real arrivedAt: root.entry?.arrivedAt ?? 0
    readonly property bool isCritical: NotificationServer.isCritical(root.notification)
    readonly property bool actionsVisible: root.notification !== null
        && (root.notification.actions.length > 0 || root.notification.hasInlineReply)
    readonly property string relativeTime: {
        if (root.arrivedAt <= 0)
            return "";
        const delta = Math.max(0, root.relativeTimeNow - root.arrivedAt);
        const minute = 60000;
        const hour = 3600000;
        const day = 86400000;
        if (delta < minute)
            return qsTr("just now");
        if (delta < hour)
            return qsTr("%1m").arg(Math.floor(delta / minute));
        if (delta < day)
            return qsTr("%1h").arg(Math.floor(delta / hour));
        return qsTr("%1d").arg(Math.floor(delta / day));
    }

    implicitWidth: parent ? parent.width : 0
    implicitHeight: idRowLayout.implicitHeight + 2 * Globals.listSpacing

    Rectangle {
        anchors.fill: parent

        visible: root.isCritical
        color: Colors.criticalCard
    }

    RowLayout {
        id: idRowLayout

        anchors {
            fill: parent
            topMargin: Globals.listSpacing
            bottomMargin: Globals.listSpacing
        }

        spacing: Globals.rowSpacing

        Rectangle {
            Layout.preferredWidth: Globals.appRailWidth
            Layout.fillHeight: true

            radius: Globals.appRailWidth / 2
            color: root.isCritical ? Colors.danger : root.appColor

            Accessible.ignored: true
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0

            spacing: Globals.listSpacing

            RowLayout {
                Layout.fillWidth: true

                spacing: Globals.rowSpacing

                UiText {
                    id: idSummaryLabel

                    Layout.fillWidth: true

                    visible: idSummaryLabel.text !== ""
                    elide: Text.ElideRight

                    text: root.notification?.summary ?? ""
                    font.pixelSize: Globals.uiTitleSize
                    font.weight: Font.DemiBold
                }

                Item {
                    Layout.fillWidth: true

                    visible: !idSummaryLabel.visible
                }

                IconButton {
                    accessibleName: qsTr("Dismiss")
                    onClicked: root.notification?.dismiss()
                }
            }

            UiText {
                id: idBodyLabel

                Layout.fillWidth: true

                visible: idBodyLabel.text !== ""
                textFormat: Text.StyledText
                wrapMode: Text.Wrap
                elide: Text.ElideRight

                text: root.notification?.body ?? ""
                color: Colors.textSubtle
            }

            RowLayout {
                id: idMetaRow

                Layout.fillWidth: true

                spacing: Globals.listSpacing

                Flow {
                    Layout.fillWidth: true

                    spacing: Globals.listSpacing
                    visible: root.actionsVisible

                    Repeater {
                        model: root.notification?.actions ?? []

                        // qmllint disable uncreatable-type
                        PillButton {
                            required property Notif.NotificationAction modelData

                            quiet: true
                            text: modelData?.text ?? ""
                            onClicked: NotificationServer.invokeAction(root.notification, modelData)
                        }
                    }

                    PillButton {
                        quiet: true
                        visible: root.notification?.hasInlineReply ?? false
                        text: qsTr("Reply")
                        highlighted: root.replyExpanded

                        onClicked: {
                            root.replyExpanded = true;
                            Qt.callLater(idReplyInput.focusInput);
                        }
                    }
                }

                Item {
                    Layout.fillWidth: true

                    visible: !root.actionsVisible
                }

                HintText {
                    verticalAlignment: Text.AlignVCenter

                    text: root.relativeTime
                }
            }

            RowLayout {
                Layout.fillWidth: true

                spacing: Globals.listSpacing
                visible: root.replyExpanded

                InputField {
                    id: idReplyInput

                    Layout.fillWidth: true

                    input.wrapMode: TextInput.Wrap
                    placeholder: root.notification?.inlineReplyPlaceholder || qsTr("Reply…")
                    Keys.onEscapePressed: root.collapseReply()
                    onAccepted: root.sendReply()
                }

                PillButton {
                    Layout.preferredWidth: implicitWidth
                    Layout.preferredHeight: implicitHeight

                    quiet: true
                    text: qsTr("Send")
                    onClicked: root.sendReply()
                }
            }
        }
    }

    Rectangle {
        id: idRowDivider

        anchors {
            left: parent.left
            right: parent.right
            bottom: parent.bottom
        }

        visible: root.showDivider
        height: Globals.hairlineHeight
        color: Colors.border
    }

    function sendReply() {
        if (NotificationServer.sendReply(root.notification, idReplyInput.text))
            root.collapseReply();
    }

    function collapseReply() {
        root.replyExpanded = false;
        idReplyInput.input.clear();
    }
}
