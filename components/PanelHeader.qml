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

    UiText {
        id: idHeaderTitle

        text: root.title
        scale: idHeaderTitlePress.scale
        activeFocusOnTab: root.titleClickable
        font.pixelSize: Globals.uiTitleSize
        font.weight: Font.DemiBold

        Accessible.role: root.titleClickable ? Accessible.Button : Accessible.StaticText
        Accessible.name: root.titleAccessibleName || root.title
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
                HoverFade { duration: Globals.reducedMotion ? 0 : Globals.hoverMs }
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
    }

    Rectangle {
        Layout.preferredWidth: Math.max(idHeaderBadgeLabel.implicitWidth + Globals.px(12), Globals.px(18))
        Layout.preferredHeight: idHeaderBadgeLabel.implicitHeight + 4

        visible: root.showBadge && root.badgeCount > 0
        radius: height / 2
        color: Colors.accent

        UiText {
            id: idHeaderBadgeLabel

            anchors.centerIn: parent

            text: root.badgeCount
            color: Colors.onAccent
            font.pixelSize: Globals.uiCaptionSize
            font.weight: Font.DemiBold
        }
    }

    Item {
        Layout.fillWidth: true
    }

    RowLayout {
        id: idHeaderActions

        spacing: 8
    }
}
