pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import qs.components
import qs.config
import qs.services

// qmllint disable uncreatable-type
PanelWindow {
    id: root

    readonly property var flow: PolkitService.flow
    readonly property string message: root.flow?.message ?? ""
    readonly property string actionId: root.flow?.actionId ?? ""
    readonly property string prompt: root.flow?.inputPrompt ?? ""
    readonly property string supplementary: root.flow?.supplementaryMessage ?? ""
    readonly property bool supplementaryIsError: root.flow?.supplementaryIsError ?? false
    readonly property bool failed: root.flow?.failed ?? false
    readonly property bool responseRequired: root.flow?.isResponseRequired ?? false
    readonly property bool passwordHidden: !root.flow?.responseVisible
    readonly property bool hasMessage: root.supplementary !== "" || root.failed
    readonly property bool messageIsError: root.supplementaryIsError || root.failed
    readonly property string messageText: root.supplementary || qsTr("Authentication failed. Try again.")
    readonly property bool verifying: root.flow !== null && !root.responseRequired

    property int focusRetries: 0

    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    visible: PolkitService.isActive

    anchors {
        top: true
        left: true
        right: true
        bottom: true
    }

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.Exclusive

    onVisibleChanged: {
        idPasswordInput.clear();
        if (!root.visible)
            return;
        idRunnerEntrance.restart();
        root.focusRetries = 0;
        Qt.callLater(root.focusInput);
    }

    onHasMessageChanged: root.shakeIfMessage()

    function submit(): void {
        if (!root.responseRequired)
            return;
        PolkitService.submit(idPasswordInput.text);
    }

    function shakeIfMessage(): void {
        Qt.callLater(root.runShake);
    }

    function runShake(): void {
        if (root.hasMessage && !Globals.reducedMotion)
            idErrorShake.shake();
    }

    function focusInput(): void {
        if (!root.visible || !root.responseRequired)
            return;
        idPasswordInput.forceActiveFocus();
        if (idPasswordInput.activeFocus)
            return;
        if (root.focusRetries < 3) {
            root.focusRetries++;
            idFocusRetryTimer.restart();
        }
    }

    Shortcut {
        sequences: ["Return", "Enter"]
        autoRepeat: false
        enabled: root.responseRequired
        onActivated: root.submit()
    }

    Shortcut {
        sequence: "Escape"
        autoRepeat: false
        enabled: root.visible
        onActivated: PolkitService.cancel()
    }

    Shortcut {
        sequence: "Tab"
        autoRepeat: false
        enabled: root.responseRequired && PolkitService.hasMultipleIdentities
        onActivated: PolkitService.cycleIdentity()
    }

    Connections {
        target: PolkitService.flow

        function onIsResponseRequiredChanged(): void {
            if (!root.responseRequired)
                return;
            idPasswordInput.clear();
            root.focusRetries = 0;
            Qt.callLater(root.focusInput);
            root.shakeIfMessage();
        }

        function onSupplementaryMessageChanged(): void {
            root.shakeIfMessage();
        }

        function onSupplementaryIsErrorChanged(): void {
            root.shakeIfMessage();
        }

        function onFailedChanged(): void {
            root.shakeIfMessage();
        }
    }

    Connections {
        target: idPasswordInput.Window.window

        function onActiveChanged(): void {
            if (idPasswordInput.Window.active)
                root.focusInput();
        }
    }

    Timer {
        id: idFocusRetryTimer

        interval: 50
        onTriggered: root.focusInput()
    }

    Rectangle {
        id: idScrim

        anchors.fill: parent
        color: Qt.rgba(Colors.background.r, Colors.background.g, Colors.background.b, Globals.polkitScrimOpacity)

        MouseArea {
            anchors.fill: parent
            onClicked: root.focusInput()
        }
    }

    Item {
        id: idRunnerSlot

        anchors.centerIn: parent

        implicitWidth: idRunner.width
        implicitHeight: idRunner.height

        Rectangle {
            id: idRunner

            width: Globals.polkitWidth
            height: idRunnerColumn.implicitHeight
            radius: Globals.panelRadius
            color: Colors.panel
            border.width: Globals.hairlineHeight
            border.color: Colors.panelBorder

            MouseArea {
                anchors.fill: parent
            }

            ColumnLayout {
                id: idRunnerColumn

                anchors.fill: parent
                spacing: 0

                Rectangle {
                    id: idMetaRow

                    Layout.fillWidth: true
                    Layout.preferredHeight: Globals.polkitMetaHeight

                    color: Colors.panel

                    RowLayout {
                        anchors {
                            fill: parent
                            leftMargin: Globals.cardHPadding
                            rightMargin: Globals.cardHPadding
                        }

                        spacing: Globals.rowSpacing

                        Text {
                            textFormat: Text.PlainText
                            text: qsTr("POLKIT")
                            color: Colors.accent

                            font {
                                family: Globals.fontFamily
                                pixelSize: Globals.uiCaptionSize
                                weight: Font.DemiBold
                                letterSpacing: Globals.uiLetterSpacing
                            }
                        }

                        UiText {
                            Layout.fillWidth: true

                            elide: Text.ElideRight
                            text: root.message
                            color: Colors.textSubtle
                            font.pixelSize: Globals.uiCaptionSize
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Globals.hairlineHeight
                    color: Colors.border
                }

                Item {
                    id: idProgressTrack

                    Layout.fillWidth: true
                    Layout.preferredHeight: Globals.hairlineHeight * 2
                    visible: root.verifying
                    clip: true

                    Rectangle {
                        id: idProgressBar

                        width: idProgressTrack.width * 0.35
                        height: idProgressTrack.height
                        color: Colors.accent

                        NumberAnimation on x {
                            running: idProgressTrack.visible && !Globals.reducedMotion
                            loops: Animation.Infinite
                            from: -idProgressBar.width
                            to: idProgressTrack.width
                            duration: Globals.progressSweepMs
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Globals.polkitInputHeight

                    color: Colors.panel

                    RowLayout {
                        anchors {
                            fill: parent
                            leftMargin: Globals.cardHPadding
                            rightMargin: Globals.cardHPadding
                        }

                        spacing: Globals.rowSpacing

                        Icon {
                            text: Icons.lock
                            size: Globals.uiIconSize
                            color: Colors.accent
                        }

                        TextInput {
                            id: idPasswordInput

                            Layout.fillWidth: true

                            enabled: root.responseRequired
                            clip: true
                            selectByMouse: true
                            echoMode: root.passwordHidden ? TextInput.Password : TextInput.Normal
                            passwordCharacter: "•"
                            color: Colors.text

                            font {
                                family: Globals.uiFontFamily
                                pixelSize: Globals.uiBodySize
                            }

                            onAccepted: root.submit()
                            onEnabledChanged: {
                                if (idPasswordInput.enabled)
                                    Qt.callLater(root.focusInput);
                            }

                            UiText {
                                anchors.fill: parent

                                verticalAlignment: Text.AlignVCenter
                                visible: idPasswordInput.text === ""
                                elide: Text.ElideRight
                                text: root.prompt || qsTr("Passphrase for %1…").arg(PolkitService.identityName)
                                color: Colors.textSubtle
                            }
                        }

                        PillButton {
                            text: qsTr("Unlock")
                            highlighted: true
                            disabled: !root.responseRequired
                            onClicked: root.submit()
                        }
                    }
                }

                Rectangle {
                    Layout.fillWidth: true

                    visible: root.hasMessage
                    implicitHeight: idMessageLabel.implicitHeight + 2 * Globals.cardPadding
                    color: root.messageIsError ? Colors.criticalCard : Colors.cardSecondary
                    border.width: Globals.hairlineHeight
                    border.color: root.messageIsError ? Colors.criticalCardBorder : Colors.border

                    transform: ErrorShake {
                        id: idErrorShake

                        offsets: [-1, 2, -3, 3, -3, 3, -3, 2, -1]
                        stepMs: 28
                    }

                    UiText {
                        id: idMessageLabel

                        anchors {
                            fill: parent
                            leftMargin: Globals.cardHPadding
                            rightMargin: Globals.cardHPadding
                            topMargin: Globals.cardPadding
                            bottomMargin: Globals.cardPadding
                        }

                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                        text: root.messageText
                        color: root.messageIsError ? Colors.danger : Colors.warning
                        font.pixelSize: Globals.uiCaptionSize
                    }
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Globals.hairlineHeight
                    color: Colors.border
                }

                Rectangle {
                    Layout.fillWidth: true
                    Layout.preferredHeight: Globals.polkitFooterHeight

                    color: Colors.panel

                    RowLayout {
                        anchors {
                            fill: parent
                            leftMargin: Globals.cardHPadding
                            rightMargin: Globals.cardHPadding
                        }

                        spacing: Globals.spacing

                        KeyHint {
                            key: "↵"
                            label: qsTr("unlock")
                        }

                        KeyHint {
                            key: "Esc"
                            label: qsTr("cancel")
                        }

                        Item {
                            Layout.fillWidth: true
                        }

                        KeyHint {
                            Layout.maximumWidth: Math.round(Globals.polkitWidth * 0.4)
                            visible: PolkitService.hasMultipleIdentities

                            key: "Tab"
                            label: PolkitService.identityName
                        }

                        Text {
                            visible: !PolkitService.hasMultipleIdentities

                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            text: PolkitService.identityName
                            color: Colors.textSubtle

                            font {
                                family: Globals.fontFamily
                                pixelSize: Globals.uiCaptionSize
                            }
                        }

                        Text {
                            Layout.maximumWidth: Math.round(Globals.polkitWidth * 0.4)

                            textFormat: Text.PlainText
                            elide: Text.ElideRight
                            text: root.actionId
                            color: Colors.textSecondary

                            font {
                                family: Globals.fontFamily
                                pixelSize: Globals.uiCaptionSize
                            }
                        }
                    }
                }
            }

            ParallelAnimation {
                id: idRunnerEntrance

                NumberAnimation {
                    target: idRunner
                    property: "scale"
                    from: 0.96
                    to: 1
                    duration: Globals.reducedMotion ? 0 : Globals.centerOpenMs
                    easing.type: Easing.BezierSpline
                    easing.bezierCurve: Globals.easeOutCurve
                }

                NumberAnimation {
                    target: idRunnerSlot
                    property: "opacity"
                    from: 0
                    to: 1
                    duration: Globals.centerOpenMs
                    easing.type: Easing.OutQuad
                }
            }
        }
    }
}
