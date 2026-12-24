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
    readonly property string name: root.network?.name ?? ""
    property bool expanded: false
    property bool keyboardSelected: false
    property real actionWidth: 0
    property bool forgetArmed: false

    readonly property bool isConnected: root.network?.connected ?? false
    // "none", "password" or "enterprise": decided by WifiService.promptFor.
    readonly property string prompt: root.network ? WifiService.promptFor(root.network) : "none"
    readonly property bool needsPassword: root.prompt === "password"
    readonly property bool enterprise: root.prompt === "enterprise"
    readonly property string failure: root.network && WifiService.failedName === root.name ? WifiService.failureText : ""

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
        Layout.fillWidth: true
        spacing: Globals.rowSpacing

        Icon {
            Layout.preferredWidth: Globals.uiIconSize

            horizontalAlignment: Text.AlignLeft
            text: Icons.wifiStrength4
            size: Globals.uiIconSize
            color: root.isConnected ? Colors.accent : Colors.textSubtle
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.topMargin: Globals.listRowVPadding
            Layout.bottomMargin: Globals.listRowVPadding

            spacing: 0

            UiText {
                Layout.fillWidth: true

                elide: Text.ElideRight
                text: root.name
                color: root.keyboardSelected ? Colors.accent : Colors.text
                font.weight: Font.Medium
            }

            UiText {
                Layout.fillWidth: true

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
                font.pixelSize: Globals.uiCaptionSize
                font.features: ({ "tnum": 1 })
            }
        }

        PillButton {
            visible: root.network?.known ?? false

            text: root.forgetArmed ? qsTr("Confirm") : qsTr("Forget")
            accessibleName: root.forgetArmed
                ? qsTr("Confirm forget %1").arg(root.name)
                : qsTr("Forget %1").arg(root.name)
            onClicked: root.forgetClicked()
        }

        PillButton {
            Layout.preferredWidth: root.actionWidth > 0 ? root.actionWidth : implicitWidth

            highlighted: root.isConnected
            disabled: root.enterprise
            text: root.isConnected ? qsTr("Disconnect") : (root.expanded ? qsTr("Cancel") : qsTr("Connect"))
            accessibleName: qsTr("%1 %2").arg(text).arg(root.name)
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
        Layout.fillWidth: true
        Layout.bottomMargin: Globals.listRowVPadding
        visible: root.expanded && root.needsPassword
        spacing: Globals.rowSpacing

        Rectangle {
            Layout.fillWidth: true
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

                Accessible.name: qsTr("Password for %1").arg(root.name)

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
            highlighted: true
            text: qsTr("Join")
            accessibleName: qsTr("Join %1").arg(root.name)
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
