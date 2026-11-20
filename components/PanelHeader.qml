pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config

// Panel header: title plus count badge, actions slot on the right.
// Owners pass buttons as children; the inner row keeps them grouped and centered.
RowLayout {
    id: root

    property string title: ""
    property int badgeCount: 0
    property bool showBadge: false
    property bool titleClickable: false
    property string titleAccessibleName: ""

    default property alias actions: idHeaderActions.data

    signal titleClicked()

    spacing: 8

    Text {
        id: idHeaderTitle

        textFormat: Text.PlainText
        text: root.title
        color: Colors.text
        scale: idHeaderTitlePress.scale
        activeFocusOnTab: root.titleClickable

        Accessible.role: root.titleClickable ? Accessible.Button : Accessible.StaticText
        Accessible.name: root.titleAccessibleName !== "" ? root.titleAccessibleName : root.title
        Accessible.onPressAction: {
            if (root.titleClickable)
                root.titleClicked();
        }
        Keys.onPressed: event => {
            if (root.titleClickable && (event.key === Qt.Key_Space || event.key === Qt.Key_Return || event.key === Qt.Key_Enter)) {
                event.accepted = true;
                root.titleClicked();
            }
        }

        Rectangle {
            id: idHeaderTitleWash

            anchors {
                fill: parent
                leftMargin: -Globals.listRowHInset
                rightMargin: -Globals.listRowHInset
                topMargin: -Globals.quietButtonVPadding
                bottomMargin: -Globals.quietButtonVPadding
            }

            z: -1
            radius: Globals.cardRadius
            color: Colors.cardSecondary
            opacity: root.titleClickable && (idHeaderTitleMouseArea.containsMouse || idHeaderTitle.activeFocus) ? 1 : 0

            Behavior on opacity {
                NumberAnimation {
                    duration: Globals.reducedMotion ? 0 : Globals.hoverMs
                    easing.type: Easing.OutQuad
                }
            }
        }

        PressScale {
            id: idHeaderTitlePress

            pressed: root.titleClickable && idHeaderTitleMouseArea.containsPress
            pressedScale: Globals.pressScaleRow
        }

        MouseArea {
            id: idHeaderTitleMouseArea

            anchors.fill: idHeaderTitleWash

            enabled: root.titleClickable
            hoverEnabled: true
            cursorShape: root.titleClickable ? Qt.PointingHandCursor : Qt.ArrowCursor
            onClicked: root.titleClicked()
        }

        font {
            family: Globals.uiFontFamily
            pixelSize: Globals.uiTitleSize
            weight: Font.DemiBold
        }
    }

    Rectangle {
        id: idHeaderBadge

        Layout.preferredWidth: Math.max(idHeaderBadgeLabel.implicitWidth + 12, 18)
        Layout.preferredHeight: idHeaderBadgeLabel.implicitHeight + 4
        Layout.alignment: Qt.AlignVCenter

        visible: root.showBadge && root.badgeCount > 0
        radius: height / 2
        color: Colors.accent

        Text {
            id: idHeaderBadgeLabel

            anchors.centerIn: parent

            textFormat: Text.PlainText
            text: root.badgeCount
            color: Colors.onAccent

            font {
                family: Globals.uiFontFamily
                pixelSize: Globals.uiCaptionSize
                weight: Font.DemiBold
            }
        }
    }

    Item {
        id: idHeaderSpacer

        Layout.fillWidth: true
        Layout.minimumWidth: 0
    }

    RowLayout {
        id: idHeaderActions

        Layout.alignment: Qt.AlignVCenter

        spacing: 8
    }
}
