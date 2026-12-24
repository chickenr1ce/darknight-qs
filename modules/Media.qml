import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Mpris
import qs.config
import qs.components
import qs.services

// Media player: left-click toggles play/pause, right-click next track, middle-click previous track; wheel cycles players; state shows in text color only (the slab forbids module backgrounds).
PanelModule {
    id: root

    readonly property MprisPlayer activePlayer: MprisPlayers.activePlayer
    readonly property bool isPlaying: activePlayer?.playbackState === MprisPlaybackState.Playing || Boolean(activePlayer?.isPlaying)

    moduleKey: "media"
    available: root.activePlayer !== null
    maxWidth: 360

    onClicked: mouse => {
        if (mouse.button === Qt.RightButton)
            MprisPlayers.next();
        else if (mouse.button === Qt.MiddleButton)
            MprisPlayers.previous();
        else
            MprisPlayers.playPause();
    }

    onWheelMoved: wheel => {
        if (wheel.angleDelta.y !== 0)
            MprisPlayers.selectPlayer(-Math.sign(wheel.angleDelta.y));
    }

    readonly property string statusGlyph: {
        if (!root.activePlayer)
            return Icons.stop;
        if (root.isPlaying)
            return Icons.play;
        if (root.activePlayer.playbackState === MprisPlaybackState.Paused)
            return Icons.pause;
        return Icons.stop;
    }

    readonly property string trackText: {
        if (!root.activePlayer)
            return "";
        const title = root.activePlayer.trackTitle ?? "";
        const artist = root.activePlayer.trackArtist ?? "";
        return artist ? (title ? `${title} - ${artist}` : artist) : title;
    }

    RowLayout {
        id: idMediaRow

        Layout.fillWidth: true
        Layout.minimumWidth: 0

        spacing: 4

        Icon {
            text: Icons.music
            size: Globals.fontPixelSize
            color: root.isPlaying ? Colors.accent : Colors.textFaint
        }

        Icon {
            text: root.statusGlyph
            size: Globals.fontPixelSize
            color: root.isPlaying ? Colors.accent : Colors.textFaint
        }

        BarText {
            id: idMediaLabel

            Layout.fillWidth: true

            visible: root.trackText !== ""
            elide: Text.ElideRight
            text: root.trackText
            color: root.isPlaying ? Colors.accent : Colors.textFaint
        }
    }
}
