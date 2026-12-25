pragma ComponentBehavior: Bound

import QtQuick
import qs.components
import qs.services
import "../services/MenuLogic.js" as MenuLogic

// The dashboard's one swappable card. Only the picked card exists; a right
// click opens the picker. DashboardService.cards lists the keys, and `types`
// holds the view of each.
Item {
    id: root

    // The item the picker draws in, so it can reach past this card.
    required property Item menuHost
    // Takes the focus back from a closed picker, so Escape reaches the panel.
    required property Item focusHome
    // Keeps the picker off the strips beside the card, where the seam curves.
    property int menuSideInset: 0
    readonly property Item menuInputBox: idCardMenu.inputBox
    readonly property bool shown: root.visible && DashboardService.dashboardVisible

    readonly property var types: ({
        petri: idPetriType,
        volume: idVolumeType
    })

    implicitHeight: idCardLoader.implicitHeight

    onShownChanged: {
        if (!root.shown)
            idCardMenu.closeMenu();
    }

    Component {
        id: idPetriType

        DashboardPetriBlock {}
    }

    Component {
        id: idVolumeType

        DashboardVolumeBlock {}
    }

    Loader {
        id: idCardLoader

        anchors.fill: parent

        sourceComponent: root.types[DashboardService.cardKey]
    }

    TapHandler {
        acceptedButtons: Qt.RightButton
        gesturePolicy: TapHandler.ReleaseWithinBounds
        onTapped: eventPoint => {
            const at = root.mapToItem(idCardMenu, eventPoint.position.x, eventPoint.position.y);
            idCardMenu.openAt(at.x, at.y);
        }
    }

    ContextMenu {
        id: idCardMenu

        parent: root.menuHost
        anchors {
            fill: parent
            leftMargin: root.menuSideInset
            rightMargin: root.menuSideInset
        }

        items: DashboardService.cards.map(card => MenuLogic.radioItem(card.key, card.title, card.key === DashboardService.cardKey))
        onClosed: Qt.callLater(root.returnFocus)
        onTriggered: item => DashboardService.setCard(item.id)
    }

    // Only when the closed picker left the focus nowhere: another tab may have
    // focused its search field by now.
    function returnFocus(): void {
        const holder = root.Window.activeFocusItem;
        if (holder === null || holder === root.menuHost)
            root.focusHome.forceActiveFocus();
    }
}
