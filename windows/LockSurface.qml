pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Effects
import QtQuick.Layouts
import QtQuick.Shapes
import Quickshell
import Quickshell.Services.Mpris
import Quickshell.Widgets
import qs.components
import qs.config
import qs.services

Item {
    id: root

    property bool preview: false
    property bool capsLock: false
    property double lastKeyAt: 0
    property int tick: 0
    property date now: new Date()

    readonly property real uiScale: Globals.lockBaseHeight > 0 ? root.height / Globals.lockBaseHeight : 1
    readonly property bool engaged: root.preview ? LockService.previewOpen : true
    readonly property string wallpaperSource: root.engaged && ThemeService.backgroundPath !== ""
        ? "file://" + encodeURI(ThemeService.backgroundPath)
        : ""

    readonly property MprisPlayer player: MprisPlayers.activePlayer
    readonly property bool playing: root.player !== null && root.player.playbackState === MprisPlaybackState.Playing
    readonly property string authState: LockService.authState
    readonly property bool powerOpen: LockService.powerOpen
    readonly property bool checking: root.authState === "checking"
    readonly property bool failed: root.authState === "failed"
    readonly property string messageText: LockService.messageText(root.authState, LockService.pamMessage, LockService.pamMessageIsError, LockService.attempts)
    readonly property bool messageIsError: LockService.messageIsError(root.authState, LockService.pamMessage, LockService.pamMessageIsError)
    readonly property string lockedSince: LockService.lockedAt > 0 ? Qt.formatDateTime(new Date(LockService.lockedAt), "HH:mm") : ""
    readonly property string volumeGlyph: AudioService.defaultSink ? AudioService.volumeGlyph(AudioService.defaultSink.audio) : Icons.volumeOff
    readonly property string volumeText: AudioService.defaultSink && AudioService.defaultSink.audio ? AudioService.percentText(AudioService.levelOf(AudioService.defaultSink)) + "%" : ""
    readonly property bool revealShown: LockService.revealShown({
        fieldLength: idLockField.text.length,
        authState: root.authState,
        powerOpen: root.powerOpen,
        msSinceLastKey: Date.now() - root.lastKeyAt,
        idleMs: Globals.lockIdleHideMs,
        tick: root.tick
    })

    focus: true

    Window.onActiveChanged: {
        if (Window.active)
            root.focusField();
    }

    onAuthStateChanged: {
        if (root.failed && !Globals.reducedMotion)
            idErrorShake.shake();
    }

    onPowerOpenChanged: Qt.callLater(root.focusField)

    Component.onCompleted: Qt.callLater(root.focusField)

    function focusField(): void {
        if (root.powerOpen)
            root.forceActiveFocus();
        else
            idLockField.forceActiveFocus();
    }

    function px(value): int {
        return Math.round(value * root.uiScale);
    }

    function noteInput(): void {
        root.lastKeyAt = Date.now();
        root.tick += 1;
        LockService.clearFailure();
    }

    function noteKeyState(event): void {
        const text = event.text || "";
        const isLetter = text.length === 1 && text.toLowerCase() !== text.toUpperCase();
        const upper = isLetter && text === text.toUpperCase();
        const shift = (event.modifiers & Qt.ShiftModifier) !== 0;
        root.capsLock = LockService.capsLockAfterKey(root.capsLock, event.key === Qt.Key_CapsLock, isLetter, upper, shift);
    }

    function submit(): void {
        const password = idLockField.text;
        if (!LockService.canSubmit(password))
            return;
        idLockField.text = "";
        root.noteInput();
        LockService.submit(password);
    }

    function handleTextKey(event): void {
        root.noteKeyState(event);
        root.noteInput();
        root.handleKey(event);
    }

    function handleKey(event): void {
        const isEscape = event.key === Qt.Key_Escape;
        if (event.key === Qt.Key_P && (event.modifiers & Qt.ControlModifier)) {
            LockService.togglePowerCard();
        } else if (root.powerOpen) {
            const isEnter = event.key === Qt.Key_Return || event.key === Qt.Key_Enter;
            const key = isEscape ? "Escape" : isEnter ? "Return" : event.text;
            if (key !== "")
                LockService.powerKey(key);
        } else if (isEscape) {
            idLockField.text = "";
        } else {
            return;
        }
        event.accepted = true;
    }

    Keys.onPressed: event => root.handleKey(event)

    Rectangle {
        anchors.fill: parent
        color: Colors.background
    }

    Image {
        id: idWallpaper

        anchors.fill: parent

        source: root.wallpaperSource
        sourceSize.width: root.width
        sourceSize.height: root.height
        fillMode: Image.PreserveAspectCrop
        asynchronous: false
        visible: false
    }

    MultiEffect {
        anchors.fill: parent

        source: idWallpaper
        autoPaddingEnabled: false
        blurEnabled: true
        blur: Globals.lockWallpaperBlur
        blurMax: root.px(Globals.lockWallpaperBlurMax)
        saturation: Globals.lockWallpaperSaturation
        visible: root.wallpaperSource !== ""
    }

    Rectangle {
        id: idScrim

        anchors.fill: parent

        color: Colors.backgroundSecondary
        opacity: Globals.lockScrimOpacity
    }

    MouseArea {
        id: idBackgroundMouseArea

        anchors.fill: parent

        onClicked: mouse => {
            if (!root.powerOpen)
                root.focusField();
            else if (!idPowerCard.contains(idPowerCard.mapFromItem(idBackgroundMouseArea, mouse.x, mouse.y)))
                LockService.closePower();
        }
    }

    Rectangle {
        anchors {
            top: parent.top
            left: parent.left
            topMargin: root.px(Globals.lockChipTop)
            leftMargin: root.px(Globals.lockChipSide)
        }

        width: idClockChipRow.implicitWidth + 2 * root.px(Globals.lockChipClockPadding)
        height: root.px(Globals.lockChipHeight)
        radius: root.px(Globals.slabRadius)
        color: Colors.background
        border.width: root.px(Globals.hairlineHeight)
        border.color: Colors.border

        RowLayout {
            id: idClockChipRow

            anchors {
                fill: parent
                leftMargin: root.px(Globals.lockChipClockPadding)
                rightMargin: root.px(Globals.lockChipClockPadding)
            }

            spacing: root.px(Globals.lockChipGap)

            Icon {
                text: Icons.lock
                size: root.px(Globals.px(Globals.fontPixelSize))
                color: Colors.accent
            }

            Text {
                textFormat: Text.PlainText
                text: Qt.formatDateTime(root.now, "HH:mm")
                color: Colors.text

                font {
                    family: Globals.fontFamily
                    pixelSize: root.px(Globals.lockTimeSize)
                    weight: Font.DemiBold
                }
            }

            UiText {
                text: Qt.formatDateTime(root.now, "ddd d MMM")
                color: Colors.textSubtle
                font.pixelSize: root.px(Globals.uiCaptionSize)
            }
        }
    }

    Rectangle {
        anchors {
            top: parent.top
            right: parent.right
            topMargin: root.px(Globals.lockChipTop)
            rightMargin: root.px(Globals.lockChipSide)
        }

        width: idStatusChipRow.implicitWidth + 2 * root.px(Globals.lockChipPadding)
        height: root.px(Globals.lockChipHeight)
        radius: root.px(Globals.slabRadius)
        color: Colors.background
        border.width: root.px(Globals.hairlineHeight)
        border.color: Colors.border

        RowLayout {
            id: idStatusChipRow

            anchors {
                fill: parent
                leftMargin: root.px(Globals.lockChipPadding)
                rightMargin: root.px(Globals.lockChipPadding)
            }

            spacing: root.px(Globals.lockChipPadding)

            Row {
                spacing: root.px(Globals.fieldPadding)

                Icon {
                    anchors.verticalCenter: parent.verticalCenter

                    text: root.volumeGlyph
                    size: root.px(Globals.px(Globals.fontPixelSize))
                    color: Colors.accent
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter

                    visible: root.volumeText !== ""
                    textFormat: Text.PlainText
                    text: root.volumeText
                    color: Colors.accent

                    font {
                        family: Globals.fontFamily
                        pixelSize: root.px(Globals.uiPillSize)
                        weight: Font.DemiBold
                    }
                }
            }

            Rectangle {
                Layout.preferredWidth: root.px(Globals.hairlineHeight)
                Layout.preferredHeight: root.px(Globals.lockChipSeparatorHeight)

                color: Colors.border
            }

            PillButton {
                Layout.preferredWidth: root.px(Globals.lockPowerButtonSize)
                Layout.preferredHeight: root.px(Globals.lockPowerButtonSize)

                ghost: true
                subtle: true
                highlighted: root.powerOpen
                icon: Icons.power
                iconSize: root.px(Globals.px(Globals.fontPixelSize))
                accessibleName: qsTr("Power")
                onClicked: LockService.togglePowerCard()
            }
        }
    }

    Text {
        id: idHeroClock

        width: parent.width
        y: root.height * Globals.lockHeroTopFraction

        horizontalAlignment: Text.AlignHCenter
        textFormat: Text.PlainText
        text: Qt.formatDateTime(root.now, "HH:mm")
        color: Colors.text

        font {
            family: Globals.fontFamily
            pixelSize: root.px(Globals.lockClockSize)
            weight: Font.DemiBold
            letterSpacing: Globals.lockClockLetterSpacing * root.uiScale
        }
    }

    UiText {
        width: parent.width
        y: idHeroClock.y + idHeroClock.height + root.px(Globals.lockHeroDateGap)

        horizontalAlignment: Text.AlignHCenter
        text: Qt.formatDateTime(root.now, "dddd d MMMM")
        color: Colors.textSubtle
        font.pixelSize: root.px(Globals.lockDateSize)
    }

    UiText {
        width: parent.width
        y: root.height * Globals.lockCardTopFraction + root.px(Globals.lockHintOffset)

        horizontalAlignment: Text.AlignHCenter
        text: qsTr("Start typing to unlock")
        color: Colors.textSubtle
        opacity: root.revealShown || root.powerOpen ? 0 : 1
        visible: opacity > 0
        font.pixelSize: root.px(Globals.uiCaptionSize)

        Behavior on opacity {
            HoverFade { duration: Globals.reducedMotion ? 0 : Globals.lockRevealMs }
        }
    }

    Card {
        anchors {
            horizontalCenter: parent.horizontalCenter
            bottom: parent.bottom
            bottomMargin: root.px(Globals.lockMediaBottomMargin)
        }

        width: root.px(Globals.lockMediaCardWidth)
        horizontalPadding: root.px(Globals.cardPadding)
        verticalPadding: root.px(Globals.cardPadding)
        radius: root.px(Globals.cardRadius)
        border.width: root.px(Globals.hairlineHeight)
        visible: root.player !== null

        RowLayout {
            id: idMediaRow

            Layout.fillWidth: true

            spacing: root.px(Globals.cardHPadding)

            ClippingRectangle {
                Layout.preferredWidth: root.px(Globals.lockCoverSize)
                Layout.preferredHeight: root.px(Globals.lockCoverSize)

                radius: root.px(Globals.radius)
                color: Colors.cardSecondary
                border.width: root.px(Globals.hairlineHeight)
                border.color: Colors.border

                Image {
                    id: idMediaArt

                    anchors.fill: parent

                    source: String(root.player?.trackArtUrl || "")
                    sourceSize.width: root.px(Globals.lockCoverSize) * 2
                    sourceSize.height: root.px(Globals.lockCoverSize) * 2
                    asynchronous: true
                    fillMode: Image.PreserveAspectCrop
                    visible: status === Image.Ready
                }

                Icon {
                    anchors.centerIn: parent

                    visible: idMediaArt.status !== Image.Ready
                    text: Icons.music
                    size: root.px(Globals.uiDisplaySize)
                    color: Colors.textSecondary
                }
            }

            ColumnLayout {
                Layout.fillWidth: true
                Layout.minimumWidth: 0
                Layout.preferredWidth: root.px(Globals.lockMediaMetaWidth)

                spacing: root.px(Globals.fieldPadding)

                UiText {
                    Layout.fillWidth: true

                    elide: Text.ElideRight
                    text: root.player?.trackTitle || ""
                    font.pixelSize: root.px(Globals.uiBodySize)
                    font.weight: Font.DemiBold
                }

                UiText {
                    id: idMediaArtist

                    Layout.fillWidth: true

                    visible: idMediaArtist.text !== ""
                    elide: Text.ElideRight
                    text: root.player?.trackArtist || ""
                    color: Colors.textSubtle
                    font.pixelSize: root.px(Globals.uiCaptionSize)
                }

                Item {
                    id: idMediaTrack

                    Layout.fillWidth: true
                    Layout.preferredHeight: root.px(Globals.meterHeight)

                    visible: MprisPlayers.hasProgress

                    Rectangle {
                        anchors.fill: parent

                        radius: height / 2
                        color: Colors.surface
                    }

                    Rectangle {
                        width: idMediaTrack.width * MprisPlayers.progress
                        height: parent.height
                        radius: height / 2
                        color: Colors.accent
                    }
                }
            }

            Row {
                spacing: root.px(Globals.lockMediaButtonGap)

                IconButton {
                    glyph: Icons.skipPrevious
                    glyphSize: root.px(Globals.px(Globals.fontPixelSize))
                    restColor: Colors.textSubtle
                    hoverColor: Colors.accent
                    disabled: !MprisPlayers.canPrevious
                    accessibleName: qsTr("Previous")
                    onClicked: MprisPlayers.previous()
                }

                IconButton {
                    glyph: root.playing ? Icons.pause : Icons.play
                    glyphSize: root.px(Globals.px(Globals.fontPixelSize))
                    restColor: Colors.accent
                    hoverColor: Colors.accent
                    disabled: !MprisPlayers.canPlayPause
                    accessibleName: root.playing ? qsTr("Pause") : qsTr("Play")
                    onClicked: MprisPlayers.playPause()
                }

                IconButton {
                    glyph: Icons.skipNext
                    glyphSize: root.px(Globals.px(Globals.fontPixelSize))
                    restColor: Colors.textSubtle
                    hoverColor: Colors.accent
                    disabled: !MprisPlayers.canNext
                    accessibleName: qsTr("Next")
                    onClicked: MprisPlayers.next()
                }
            }
        }
    }

    Card {
        anchors.horizontalCenter: parent.horizontalCenter

        width: root.px(Globals.lockCardWidth)
        y: root.height * Globals.lockCardTopFraction + (root.revealShown ? 0 : root.px(Globals.lockCardSlide))
        horizontalPadding: root.px(Globals.lockCardPadding)
        verticalPadding: root.px(Globals.lockCardPadding)
        contentSpacing: root.px(Globals.spacing)
        radius: root.px(Globals.cardRadius)
        border.width: root.px(Globals.hairlineHeight)
        opacity: root.revealShown ? 1 : 0

        Behavior on opacity {
            HoverFade { duration: Globals.reducedMotion ? 0 : Globals.lockRevealMs }
        }

        Behavior on y {
            EaseOut { ms: Globals.lockRevealMs }
        }

        RowLayout {
            Layout.fillWidth: true

            spacing: root.px(Globals.lockFieldGap)

            Rectangle {
                Layout.preferredWidth: root.px(Globals.lockAvatarSize)
                Layout.preferredHeight: root.px(Globals.lockAvatarSize)

                radius: height / 2
                color: Colors.accent

                UiText {
                    anchors.centerIn: parent

                    text: LockService.userInitial
                    color: Colors.onAccent
                    font.pixelSize: root.px(Globals.uiCaptionSize)
                    font.weight: Font.Bold
                }
            }

            UiText {
                elide: Text.ElideRight
                text: LockService.userName
                font.pixelSize: root.px(Globals.uiBodySize)
                font.weight: Font.DemiBold
            }

            Item {
                Layout.fillWidth: true
            }

            UiText {
                text: qsTr("locked since %1").arg(root.lockedSince)
                color: Colors.textSubtle
                font.pixelSize: root.px(Globals.uiCaptionSize)
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: root.px(Globals.lockFieldHeight)

            radius: root.px(Globals.cardRadius)
            color: root.failed ? Colors.criticalCard : Colors.cardSecondary
            border.width: root.px(Globals.hairlineHeight)
            border.color: root.failed ? Colors.criticalCardBorder : (idLockField.text !== "" ? Colors.mixInto(Colors.surface, Colors.accent, Globals.lockFieldFocusMix) : Colors.border)

            transform: ErrorShake {
                id: idErrorShake

                offsets: [-1, 0.875, -0.5, 0.25].map(share => Math.round(root.px(Globals.lockShakeAmplitude) * share))
                stepMs: Globals.lockShakeStepMs
            }

            RowLayout {
                anchors {
                    fill: parent
                    leftMargin: root.px(Globals.lockFieldPadding)
                    rightMargin: root.px(Globals.lockFieldPadding)
                }

                spacing: root.px(Globals.lockFieldGap)

                Icon {
                    text: Icons.lock
                    size: root.px(Globals.px(Globals.fontPixelSize))
                    color: root.failed ? Colors.danger : (idLockField.text !== "" ? Colors.accent : Colors.textSubtle)
                }

                TextInput {
                    id: idLockField

                    Layout.fillWidth: true

                    enabled: !root.powerOpen
                    readOnly: root.checking
                    clip: true
                    selectByMouse: false
                    echoMode: TextInput.Password
                    passwordCharacter: "●"
                    inputMethodHints: Qt.ImhSensitiveData | Qt.ImhNoPredictiveText
                    color: root.checking ? Colors.accent : Colors.text

                    font {
                        family: Globals.fontFamily
                        pixelSize: root.px(Globals.uiBodySize)
                        letterSpacing: Globals.lockDotLetterSpacing * root.uiScale
                    }

                    onTextChanged: root.noteInput()
                    onAccepted: root.submit()
                    Keys.onPressed: event => root.handleTextKey(event)

                    UiText {
                        anchors.fill: parent

                        visible: idLockField.text === "" && !root.failed
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                        text: qsTr("Password")
                        color: Colors.textFaint
                        font.pixelSize: root.px(Globals.uiBodySize)
                    }
                }

                Rectangle {
                    Layout.preferredWidth: idCapsLabel.implicitWidth + 2 * root.px(Globals.fieldPadding)
                    Layout.preferredHeight: idCapsLabel.implicitHeight + 2 * root.px(Globals.hairlineHeight)

                    visible: root.capsLock
                    radius: root.px(Globals.pillRadius)
                    color: Colors.mixInto(Colors.background, Colors.yellow, Globals.lockCapsTint)

                    Text {
                        id: idCapsLabel

                        anchors.centerIn: parent

                        textFormat: Text.PlainText
                        text: qsTr("CAPS")
                        color: Colors.yellow

                        font {
                            family: Globals.fontFamily
                            pixelSize: root.px(Globals.lockCapsSize)
                            weight: Font.DemiBold
                        }
                    }
                }

                Item {
                    id: idSpinner

                    Layout.preferredWidth: root.px(Globals.lockSpinnerSize)
                    Layout.preferredHeight: root.px(Globals.lockSpinnerSize)

                    opacity: root.checking ? 1 : 0

                    Rectangle {
                        anchors.fill: parent

                        radius: width / 2
                        color: Colors.cardSecondary
                        border.width: root.px(Globals.lockSpinnerWidth)
                        border.color: Colors.surface
                    }

                    Shape {
                        anchors.fill: parent
                        preferredRendererType: Shape.CurveRenderer

                        ShapePath {
                            strokeColor: Colors.accent
                            strokeWidth: root.px(Globals.lockSpinnerWidth)
                            fillColor: "transparent"
                            capStyle: ShapePath.RoundCap

                            PathAngleArc {
                                centerX: idSpinner.width / 2
                                centerY: idSpinner.height / 2
                                radiusX: idSpinner.width / 2 - root.px(Globals.lockSpinnerWidth) / 2
                                radiusY: idSpinner.height / 2 - root.px(Globals.lockSpinnerWidth) / 2
                                startAngle: -90
                                sweepAngle: 90
                            }
                        }
                    }

                    RotationAnimator {
                        target: idSpinner
                        from: 0
                        to: 360
                        duration: Globals.lockSpinnerTurnMs
                        loops: Animation.Infinite
                        running: root.checking && !Globals.reducedMotion
                    }
                }
            }
        }

        UiText {
            Layout.fillWidth: true
            Layout.minimumHeight: root.px(Globals.lockMessageHeight)

            elide: Text.ElideRight
            text: root.messageText
            color: root.messageIsError ? Colors.danger : Colors.textSubtle
            font.pixelSize: root.px(Globals.uiCaptionSize)
        }
    }

    Card {
        id: idPowerCard

        x: root.width - root.px(Globals.lockChipSide) - width
        y: root.px(Globals.lockChipTop) + root.px(Globals.lockChipHeight) + root.px(Globals.lockPowerCardGap) + (root.powerOpen ? 0 : -root.px(Globals.lockPowerCardSlide))
        width: root.px(Globals.lockPowerCardWidth)
        horizontalPadding: root.px(Globals.lockChipPadding)
        verticalPadding: 0
        contentSpacing: 0
        radius: root.px(Globals.cardRadius)
        border.width: root.px(Globals.hairlineHeight)
        opacity: root.powerOpen ? 1 : 0
        visible: root.powerOpen || opacity > 0

        Behavior on opacity {
            HoverFade { duration: Globals.reducedMotion ? 0 : Globals.hoverMs }
        }

        Behavior on y {
            EaseOut {}
        }

        RowLayout {
            id: idPowerHeader

            Layout.fillWidth: true
            Layout.leftMargin: root.px(Globals.cardHPadding)
            Layout.rightMargin: root.px(Globals.cardHPadding)
            Layout.topMargin: root.px(Globals.cardPadding)
            Layout.bottomMargin: root.px(Globals.cardPadding)

            spacing: root.px(Globals.rowSpacing)

            UiText {
                text: qsTr("Power")
                font.pixelSize: root.px(Globals.uiTitleSize)
                font.weight: Font.DemiBold
            }

            UiText {
                Layout.fillWidth: true

                elide: Text.ElideRight
                text: PowerService.headerSub
                color: Colors.textSubtle
                font.pixelSize: root.px(Globals.uiCaptionSize)
            }
        }

        Column {
            id: idPowerRows

            Layout.fillWidth: true

            spacing: 0

            Repeater {
                id: idPowerRepeater

                model: LockService.powerActions

                delegate: PowerActionRow {
                    id: idPowerRow

                    required property var modelData
                    required property int index

                    width: idPowerRows.width
                    glyphSize: root.px(Globals.uiDisplaySize)
                    layoutScale: root.uiScale
                    label: idPowerRow.modelData.label
                    glyph: idPowerRow.modelData.glyph
                    hint: idPowerRow.modelData.hint
                    armed: LockService.powerArmed === idPowerRow.modelData.id
                    separator: idPowerRow.index < LockService.powerActions.length - 1
                    onActivated: LockService.armPower(idPowerRow.modelData.id)
                }
            }
        }

        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: root.px(Globals.hairlineHeight)

            color: Colors.border
        }

        RowLayout {
            id: idPowerFooter

            Layout.fillWidth: true
            Layout.leftMargin: root.px(Globals.cardHPadding)
            Layout.rightMargin: root.px(Globals.cardHPadding)
            Layout.topMargin: root.px(Globals.cardPadding)
            Layout.bottomMargin: root.px(Globals.cardPadding)

            spacing: root.px(Globals.rowSpacing)

            UiText {
                id: idPowerQuestion

                Layout.fillWidth: true

                elide: Text.ElideRight
                text: LockService.powerQuestion
                color: Colors.textSubtle
                font.pixelSize: root.px(Globals.uiCaptionSize)
            }

            PillButton {
                id: idPowerCancel

                Layout.preferredHeight: root.px(Globals.lockPowerActionHeight)

                disabled: LockService.powerArmed === ""
                labelSize: root.px(Globals.uiPillSize)
                text: qsTr("Cancel")
                onClicked: LockService.cancelPower()
            }

            PillButton {
                id: idPowerConfirm

                Layout.preferredHeight: root.px(Globals.lockPowerActionHeight)

                disabled: LockService.powerArmed === ""
                highlighted: LockService.powerArmed !== ""
                labelSize: root.px(Globals.uiPillSize)
                text: qsTr("Confirm")
                onClicked: LockService.confirmPower()
            }
        }
    }

    Timer {
        id: idClockTimer

        interval: Globals.lockClockTickMs
        running: root.engaged
        repeat: true
        triggeredOnStart: true
        onTriggered: root.now = new Date()
    }

    Timer {
        interval: Globals.lockRevealTickMs
        running: root.engaged
        repeat: true
        onTriggered: root.tick += 1
    }

    Connections {
        target: LockService

        enabled: root.preview

        function onPreviewPhaseChanged(): void {
            const phase = LockService.previewPhase;
            const typing = phase === "typing" || phase === "checking";
            idLockField.text = typing ? "preview" : "";
            if (typing || phase === "failed")
                root.lastKeyAt = Date.now();
            else
                root.lastKeyAt = 0;
            root.tick += 1;
        }
    }
}
