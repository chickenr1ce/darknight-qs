pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import qs.services

// One Wi-Fi network. `network` is the live WifiNetwork from WifiService.networks;
// it stays the same object while the list reorders, so typed text and focus
// survive signal updates. The password field is shown only while `expanded` is
// set by the centre.
ColumnLayout {
    id: root

    property QtObject network: null
    property bool expanded: false
    property bool keyboardSelected: false
    property real actionWidth: 0
    property bool forgetArmed: false

    readonly property bool isConnected: Boolean(root.network && root.network.connected)
    // "none", "password" or "enterprise": decided by WifiService.promptFor.
    readonly property string prompt: root.network ? WifiService.promptFor(root.network) : "none"
    readonly property bool needsPassword: root.prompt === "password"
    readonly property bool enterprise: root.prompt === "enterprise"
    readonly property string failure: root.network && WifiService.failedName === root.network.name ? WifiService.failureText : ""

    signal connectRequested()
    signal submitPassword(string psk)
    signal cancelPassword()
    signal forgetRequested()

    spacing: 0

    function focusPassword(): void {
        if (idPassword.visible)
            idPassword.forceActiveFocus();
    }

    // Forget takes two clicks: the first arms it, the second within
    // Globals.forgetArmMs removes the network.
    function forgetClicked(): void {
        if (root.forgetArmed) {
            idForgetTimer.stop();
            root.forgetArmed = false;
            root.forgetRequested();
        } else {
            root.forgetArmed = true;
            idForgetTimer.restart();
        }
    }

    Timer {
        id: idForgetTimer

        interval: Globals.forgetArmMs
        onTriggered: root.forgetArmed = false
    }

    RowLayout {
        id: idMainRow

        Layout.fillWidth: true
        spacing: Globals.rowSpacing

        Icon {
            id: idSignalGlyph

            Layout.preferredWidth: Globals.uiIconSize
            Layout.alignment: Qt.AlignVCenter

            horizontalAlignment: Text.AlignLeft
            text: Icons.wifiStrength4
            size: Globals.uiIconSize
            color: root.isConnected ? Colors.accent : Colors.textSubtle
        }

        ColumnLayout {
            id: idLabels

            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.alignment: Qt.AlignVCenter
            Layout.topMargin: Globals.listRowVPadding
            Layout.bottomMargin: Globals.listRowVPadding

            spacing: 0

            Text {
                id: idNetworkName

                Layout.fillWidth: true
                Layout.minimumWidth: 0

                textFormat: Text.PlainText
                elide: Text.ElideRight
                text: root.network ? root.network.name : ""
                color: root.keyboardSelected ? Colors.accent : Colors.text

                font {
                    family: Globals.uiFontFamily
                    pixelSize: Globals.uiBodySize
                    weight: Font.Medium
                }
            }

            Text {
                id: idNetworkStatus

                Layout.fillWidth: true
                Layout.minimumWidth: 0

                textFormat: Text.PlainText
                elide: Text.ElideRight
                text: {
                    if (root.failure !== "")
                        return root.failure;
                    if (root.enterprise)
                        return qsTr("Enterprise networks aren't supported here");
                    if (!root.network)
                        return "";
                    return qsTr("%1 · %2%").arg(WifiService.securityLabel(root.network)).arg(WifiService.signalPercent(root.network));
                }
                color: root.failure !== "" ? Colors.danger : (root.isConnected ? Colors.accent : Colors.textSubtle)

                font {
                    family: Globals.uiFontFamily
                    pixelSize: Globals.uiCaptionSize
                    features: ({ "tnum": 1 })
                }
            }
        }

        PillButton {
            id: idForget

            Layout.alignment: Qt.AlignVCenter
            visible: Boolean(root.network && root.network.known)

            text: root.forgetArmed ? qsTr("Confirm") : qsTr("Forget")
            accessibleName: root.forgetArmed
                ? qsTr("Confirm forget %1").arg(root.network ? root.network.name : "")
                : qsTr("Forget %1").arg(root.network ? root.network.name : "")
            onClicked: root.forgetClicked()
        }

        PillButton {
            id: idNetworkAction

            Layout.alignment: Qt.AlignVCenter
            Layout.preferredWidth: root.actionWidth > 0 ? root.actionWidth : implicitWidth

            highlighted: root.isConnected
            disabled: root.enterprise
            text: root.isConnected ? qsTr("Disconnect") : (root.expanded ? qsTr("Cancel") : qsTr("Connect"))
            accessibleName: qsTr("%1 %2").arg(text).arg(root.network ? root.network.name : "")
            onClicked: {
                if (root.isConnected)
                    WifiService.disconnect();
                else if (root.expanded)
                    root.cancelPassword();
                else
                    root.connectRequested();
            }
        }
    }

    // Password entry: the only place the PSK exists. It leaves through
    // submitPassword and is cleared straight after.
    RowLayout {
        id: idPasswordRow

        Layout.fillWidth: true
        Layout.bottomMargin: Globals.listRowVPadding
        visible: root.expanded && root.needsPassword
        spacing: Globals.rowSpacing

        Rectangle {
            id: idPasswordField

            Layout.fillWidth: true
            Layout.minimumWidth: 0
            implicitHeight: idPassword.implicitHeight + 2 * Globals.listRowVPadding
            radius: Globals.pillRadius
            color: Colors.cardSecondary
            border.width: idPassword.activeFocus ? 1 : 0
            border.color: Colors.accent

            TextInput {
                id: idPassword

                anchors {
                    left: parent.left
                    right: parent.right
                    verticalCenter: parent.verticalCenter
                    leftMargin: Globals.pillHPadding
                    rightMargin: Globals.pillHPadding
                }

                // Hidden by default; the field never echoes the PSK.
                echoMode: TextInput.Password
                passwordCharacter: "•"
                color: Colors.text
                selectionColor: Colors.accent
                selectedTextColor: Colors.onAccent
                clip: true

                font {
                    family: Globals.uiFontFamily
                    pixelSize: Globals.uiBodySize
                }

                Accessible.name: qsTr("Password for %1").arg(root.network ? root.network.name : "")

                onAccepted: {
                    const psk = idPassword.text;
                    idPassword.clear();
                    root.submitPassword(psk);
                }

                // The window-level Escape shortcut would otherwise take the key
                // first. Accepting the override lets Escape reach this field,
                // which cancels the prompt before anything else.
                Keys.onShortcutOverride: event => {
                    if (event.key === Qt.Key_Escape)
                        event.accepted = true;
                }
                Keys.onEscapePressed: event => {
                    idPassword.clear();
                    root.cancelPassword();
                }
            }

            Text {
                anchors.fill: idPassword
                visible: idPassword.text === "" && !idPassword.activeFocus
                verticalAlignment: Text.AlignVCenter
                textFormat: Text.PlainText
                text: qsTr("Password")
                color: Colors.textSubtle
                font: idPassword.font
            }
        }

        PillButton {
            id: idJoin

            Layout.alignment: Qt.AlignVCenter
            highlighted: true
            text: qsTr("Join")
            accessibleName: qsTr("Join %1").arg(root.network ? root.network.name : "")
            onClicked: idPassword.accepted()
        }
    }

    onExpandedChanged: {
        if (root.expanded && root.needsPassword)
            Qt.callLater(root.focusPassword);
        else
            idPassword.clear();
    }
}
