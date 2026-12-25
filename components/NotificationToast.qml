pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
// Aliased: the bare name resolves to the C++ type, shadowing the singleton (docs/dev/qml-traps.md).
import Quickshell.Services.Notifications as Notif
import qs.components
import qs.config
import qs.services

// Transient toast: hover-paused decay; critical toasts never expire and dismiss on click.
Rectangle {
    id: root

    required property Notif.Notification toast

    readonly property bool isCritical: NotificationServer.isCritical(toast)
    // expireTimeout arrives in milliseconds despite the docs claiming seconds; 0 clamps instead of sticking, -1 falls back to 5s.
    readonly property int timeoutMs: {
        const requested = root.toast?.expireTimeout ?? -1;
        return requested === 0 ? Globals.toastStickyClampMs : requested > 0 ? Math.round(requested) : 5000;
    }
    readonly property bool hovered: idToastHoverArea.containsMouse

    property real decayProgress: 1.0

    implicitWidth: Globals.toastWidth
    implicitHeight: idToastLayout.implicitHeight
        + idToastLayout.anchors.topMargin + idToastLayout.anchors.bottomMargin

    radius: Globals.cardRadius
    color: root.isCritical ? Colors.criticalCard : Colors.card
    border.width: 1
    border.color: root.isCritical ? Colors.criticalCardBorder : Colors.border

    Component.onCompleted: idEntranceAnimator.start()

    ParallelAnimation {
        id: idEntranceAnimator

        NumberAnimation {
            target: root
            property: "opacity"
            from: 0
            to: 1
            duration: Globals.toastMs
            easing.type: Easing.OutQuad
        }
        NumberAnimation {
            target: idEntranceSlide
            property: "x"
            from: Globals.reducedMotion ? 0 : 48
            to: 0
            duration: Globals.toastMs
            easing.type: Easing.BezierSpline
            easing.bezierCurve: Globals.easeOutCurve
        }
    }

    // Pause (not restart) on hover, so hovering can't extend dismissal past the timeout.
    NumberAnimation {
        target: root
        property: "decayProgress"
        duration: Math.max(root.timeoutMs, 1)
        from: 1.0
        to: 0.0
        easing.type: Easing.Linear
        // Requesting paused on a stopped animator warns, so gate on running (critical toasts never run).
        running: !root.isCritical
        paused: running && root.hovered
        // Timeout hides the popup only; history persists until dismissed, so retire instead of expiring.
        // The row can be retired while decay still runs; the retire scan no-ops then.
        onFinished: {
            if (root.toast !== null)
                NotificationServer.retireToast(root.toast);
        }
    }

    transform: Translate {
        id: idEntranceSlide
    }

    // Under the pills and close button so their handlers win; a bare click dismisses (this clears sticky criticals).
    MouseArea {
        anchors.fill: parent
        onClicked: root.toast.dismiss()
    }

    ColumnLayout {
        id: idToastLayout

        anchors {
            fill: parent
            margins: Globals.cardPadding
            leftMargin: Globals.cardHPadding
            rightMargin: Globals.cardHPadding
        }

        spacing: 6

        RowLayout {
            id: idHeaderRow

            Layout.fillWidth: true

            spacing: 8

            UiText {
                Layout.fillWidth: true

                elide: Text.ElideRight

                text: root.toast?.appName.toUpperCase() ?? ""
                color: root.isCritical ? Colors.danger : Colors.accent

                font {
                    pixelSize: Globals.uiCaptionSize
                    weight: Font.Medium
                    letterSpacing: 0.6
                }
            }

            IconButton {
                id: idCloseButton

                Layout.preferredWidth: Globals.px(18)
                Layout.preferredHeight: Globals.px(18)

                // Hover comes from probeOver, not containsMouse: the topmost probe captures all hover above this button.
                probeHovered: root.probeOver(idCloseButton)
                onClicked: root.toast.dismiss()
            }
        }

        UiText {
            id: idSummaryLabel

            Layout.fillWidth: true

            visible: idSummaryLabel.text !== ""
            elide: Text.ElideRight

            text: root.toast?.summary ?? ""
            font.pixelSize: Globals.uiTitleSize
            font.weight: Font.DemiBold
        }

        UiText {
            id: idBodyLabel

            Layout.fillWidth: true

            visible: idBodyLabel.text !== ""
            textFormat: Text.StyledText
            wrapMode: Text.Wrap
            maximumLineCount: 4
            elide: Text.ElideRight

            text: root.toast?.body ?? ""
            color: Colors.textSubtle
        }

        Flow {
            Layout.fillWidth: true
            Layout.topMargin: 2

            spacing: 5
            visible: idActions.count > 0

            Repeater {
                id: idActions

                model: root.toast?.actions ?? []

                // qmllint disable uncreatable-type
                PillButton {
                    id: idActionPill

                    required property Notif.NotificationAction modelData

                    // Delegates outlive their action during displaced teardown; null-guard the dead modelData.
                    text: modelData?.text ?? ""
                    probeHovered: root.probeOver(idActionPill)
                    onClicked: NotificationServer.invokeAction(root.toast, modelData)
                }
            }
        }
    }

    Rectangle {
        anchors {
            bottom: parent.bottom
            left: parent.left
            right: parent.right
        }

        height: 2
        radius: 1
        color: Colors.cardSecondary
        visible: !root.isCritical

        Rectangle {
            anchors {
                top: parent.top
                bottom: parent.bottom
                left: parent.left
            }

            width: parent.width * root.decayProgress
            radius: 1
            color: Colors.accent
        }
    }

    // On top: StyledText accepts hover itself and would shadow a probe underneath; Qt.NoButton keeps clicks passing through.
    MouseArea {
        id: idToastHoverArea

        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        hoverEnabled: true
        cursorShape: Qt.PointingHandCursor
    }

    // Pills/close never receive hover (probe sits above); they bind highlight to probe-relative geometry.
    function probeOver(item) {
        return root.hovered && item.contains(item.mapFromItem(root, idToastHoverArea.mouseX, idToastHoverArea.mouseY));
    }
}
