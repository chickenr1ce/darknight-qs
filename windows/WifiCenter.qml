pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls as Controls
import QtQuick.Layouts
import Quickshell
import qs.components
import qs.config
import qs.dev
import qs.services

PanelShell {
    id: root

    // Name of the network whose password field is open, if any.
    property string expandedName: ""
    property int selectedIndex: -1

    readonly property var networks: WifiService.networks
    readonly property int bodyScrollMax: Math.max(0,
        Globals.centerMaxHeight - 2 * Globals.panelPadding
        - idWifiHeader.implicitHeight - Globals.spacing)
    readonly property real actionWidth: {
        const font = idActionFont.font;
        const labels = [qsTr("Connect"), qsTr("Disconnect"), qsTr("Cancel"), qsTr("Join")];
        return font ? Math.max(...labels.map(label => idActionFont.advanceWidth(label))) + 2 * Globals.pillHPadding : 0;
    }

    readonly property string stateText: {
        if (!WifiService.available)
            return qsTr("No Wi-Fi adapter");
        if (WifiService.hardwareBlocked)
            return qsTr("Wi-Fi is blocked by a hardware switch");
        if (!WifiService.enabled)
            return qsTr("Wi-Fi is off");
        if (root.networks.length === 0)
            return qsTr("Searching for networks…");
        return "";
    }

    panel: WifiService.panelState
    geometryName: "wifi.panel"
    panelWidth: Globals.centerWidth

    Component.onCompleted: {
        DevGeometry.register("wifi.card", idWifiBody);
    }
    Component.onDestruction: DevGeometry.unregister("wifi.card")

    // Connect or disconnect from one row. A network whose prompt is "password"
    // toggles its password field instead of connecting straight away. An
    // enterprise network has no working prompt, so it does nothing here.
    function activate(network: var): void {
        if (!network)
            return;
        if (network.connected) {
            WifiService.disconnect();
            return;
        }
        const prompt = WifiService.promptFor(network);
        if (prompt === "enterprise")
            return;
        if (prompt === "password") {
            root.expandedName = root.expandedName === network.name ? "" : network.name;
            return;
        }
        root.expandedName = "";
        WifiService.connect(network, "");
    }

    function submit(network: var, psk: string): void {
        root.expandedName = "";
        WifiService.connect(network, psk);
        root.returnFocus();
    }

    function cancelPrompt(): void {
        root.expandedName = "";
        root.returnFocus();
    }

    function forget(network: var): void {
        root.expandedName = "";
        WifiService.forget(network);
        root.returnFocus();
    }

    function returnFocus(): void {
        idWifiBody.forceActiveFocus();
    }

    // Enter acts on the selected row, unless a password field is open.
    function activateSelected(): void {
        if (root.expandedName !== "")
            return;
        if (root.selectedIndex >= 0 && root.selectedIndex < root.networks.length)
            root.activate(root.networks[root.selectedIndex]);
    }

    function moveSelection(step: int): void {
        if (root.networks.length === 0)
            return;
        const count = root.networks.length;
        root.selectedIndex = root.selectedIndex < 0
            ? (step > 0 ? 0 : count - 1)
            : (root.selectedIndex + step + count) % count;
        const row = idRepeater.itemAt(root.selectedIndex);
        if (row)
            idWifiFlickable.contentY = Math.max(0, Math.min(row.y, idWifiFlickable.contentHeight - idWifiFlickable.height));
    }

    // A failed connect that needs secrets (NoSecrets) on a network we know reopens
    // the password field, since the stored secret is missing or stale.
    function reopenIfSecretsMissing(): void {
        if (WifiService.failedKey !== "noSecrets")
            return;
        const network = WifiService.networks.find(item => item.name === WifiService.failedName);
        if (network && WifiService.promptFor(network) === "password")
            root.expandedName = network.name;
    }

    // Selection is by row index, so a change in the list order clears it.
    Connections {
        target: WifiService

        function onNetworksChanged(): void {
            root.selectedIndex = -1;
        }

        function onFailureCountChanged(): void {
            root.reopenIfSecretsMissing();
        }
    }

    // Closing the panel drops any open prompt and the keyboard selection.
    Connections {
        target: WifiService.panelState

        function onVisibleChanged(): void {
            if (!WifiService.panelState.visible) {
                root.selectedIndex = -1;
                root.expandedName = "";
            }
        }
    }

    PanelHeader {
        id: idWifiHeader

        title: qsTr("Wi-Fi")
        showBadge: false

        ToggleSwitch {
            id: idRadioSwitch

            Layout.alignment: Qt.AlignVCenter

            checked: WifiService.enabled
            disabled: !WifiService.available || WifiService.hardwareBlocked
            accessibleName: qsTr("Wi-Fi radio")
            onToggled: WifiService.toggleEnabled()
        }
    }

    Item {
        id: idWifiBodySlot

        Layout.fillWidth: true
        Layout.preferredHeight: Math.min(idWifiBody.implicitHeight, root.bodyScrollMax)

        Flickable {
            id: idWifiFlickable

            anchors {
                fill: parent
                leftMargin: -Globals.listRowHInset
                rightMargin: -Globals.listRowHInset
            }

            contentWidth: width
            contentHeight: idWifiBody.implicitHeight
            clip: true
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds
            Controls.ScrollBar.vertical: ScrollBar { id: idWifiScrollBar }

            // Keyboard navigation: Up/Down move the selection, Enter acts on it.
            ColumnLayout {
                id: idWifiBody

                x: Globals.listRowHInset
                width: idWifiBodySlot.width

                spacing: Globals.listSpacing
                focus: true

                Keys.onUpPressed: root.moveSelection(-1)
                Keys.onDownPressed: root.moveSelection(1)
                Keys.onReturnPressed: root.activateSelected()
                Keys.onEnterPressed: root.activateSelected()

                EmptyStateText {
                    id: idWifiState

                    Layout.fillWidth: true
                    Layout.minimumWidth: 0

                    visible: root.stateText !== ""
                    text: root.stateText
                }

                SectionLabel {
                    id: idNetworksLabel

                    Layout.fillWidth: true
                    Layout.minimumWidth: 0

                    visible: WifiService.enabled
                    text: qsTr("Networks")
                }

                ColumnLayout {
                    id: idWifiList

                    Layout.fillWidth: true

                    visible: WifiService.enabled
                    spacing: 0

                    // ScriptModel diffs by object identity, so a row keeps its
                    // delegate (and any typed password) when the list reorders.
                    Repeater {
                        id: idRepeater

                        model: ScriptModel {
                            values: WifiService.enabled ? root.networks : []
                        }

                        WifiNetworkRow {
                            id: idNetworkRow

                            Layout.fillWidth: true

                            required property var modelData
                            required property int index

                            network: idNetworkRow.modelData
                            actionWidth: root.actionWidth
                            expanded: root.expandedName === idNetworkRow.modelData.name
                            keyboardSelected: root.selectedIndex === idNetworkRow.index

                            onConnectRequested: root.activate(idNetworkRow.modelData)
                            onCancelPassword: root.cancelPrompt()
                            onSubmitPassword: psk => root.submit(idNetworkRow.modelData, psk)
                            onForgetRequested: root.forget(idNetworkRow.modelData)
                        }
                    }
                }
            }
        }

        SmoothWheel {
            id: idWifiSmoothWheel

            flickable: idWifiFlickable
        }
    }

    RowLayout {
        id: idNameInBarRow

        Layout.fillWidth: true

        visible: WifiService.available
        spacing: Globals.rowSpacing

        Text {
            id: idNameInBarLabel

            Layout.fillWidth: true
            Layout.minimumWidth: 0

            textFormat: Text.PlainText
            elide: Text.ElideRight
            text: qsTr("Show network name in bar")
            color: Colors.text

            font {
                family: Globals.uiFontFamily
                pixelSize: Globals.uiBodySize
            }
        }

        ToggleSwitch {
            id: idNameInBarSwitch

            Layout.alignment: Qt.AlignVCenter

            checked: WifiService.showNameInBar
            accessibleName: qsTr("Show network name in bar")
            onToggled: WifiService.setShowNameInBar(!WifiService.showNameInBar)
        }
    }

    FontMetrics {
        id: idActionFont

        font {
            family: Globals.uiFontFamily
            pixelSize: Globals.uiPillSize
            weight: Font.Medium
        }
    }
}
