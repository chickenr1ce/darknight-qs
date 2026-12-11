pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.config
import qs.components
import qs.services

// ActiveWindow — focused client title from Hyprland, shown on every bar.
ModuleBox {
    id: root

    property ShellScreen triggerScreen: null

    // activeToplevel goes stale and the socket never replays focus, so track it from the event stream seeded once via hyprctl.
    property string focusedTitle
    property int maxChars: 100

    readonly property string title: root.focusedTitle
    readonly property bool hasTitle: root.title !== ""

    onClicked: {
        const centerX = Globals.triggerCenterX(root, root.triggerScreen);
        DashboardService.toggleDashboardAt(root.triggerScreen, centerX);
    }

    // Monospace means one measured glyph caps the label at maxChars; also clamped
    // to the bar interior, past which the compositor clips raw instead of eliding.
    readonly property int maxCharsWidth: Math.ceil(idCharMetrics.advanceWidth * root.maxChars)
    readonly property int visibleBarWidth: parent.width - 2 * Globals.slabInset
    // Free width on the narrower side of the centered title, between the bar
    // center and the nearest module cluster (set by shell.qml; -1 = unbounded).
    // The title is centered, so it may use twice that, and it elides instead
    // of drawing over the modules when the bar is crowded.
    property real centerRoom: -1
    readonly property int clusterWidth: root.centerRoom < 0 ? root.visibleBarWidth : Math.floor(2 * root.centerRoom)

    // ModuleBox treats 0 as "no cap", so a full squeeze keeps 1 px.
    maxWidth: Math.max(1, Math.min(root.maxCharsWidth, root.visibleBarWidth, root.clusterWidth))

    Component.onCompleted: idTitleSeedProcess.running = true

    TextMetrics {
        id: idCharMetrics

        font.family: Globals.fontFamily
        font.pixelSize: Globals.fontPixelSize
        text: "M"
    }

    // Keeps the dashboard trigger mounted with a placeholder when no window is
    // focused, so an empty workspace still has a hit target.
    Text {
        id: idWindowLabel

        Layout.fillWidth: true
        Layout.minimumWidth: 0

        text: root.hasTitle ? root.title : qsTr("Desktop")
        color: root.hasTitle ? Colors.accent : Colors.textFaint
        textFormat: Text.PlainText
        elide: Text.ElideRight
        font.family: Globals.fontFamily
        font.pixelSize: Globals.fontPixelSize
    }

    // One-shot seed: the socket streams changes only. "Invalid" fails JSON.parse and clears; skipped if an event already won the race.
    Process {
        id: idTitleSeedProcess

        command: ["hyprctl", "activewindow", "-j"]
        stdout: StdioCollector {
            id: idTitleSeedCollector

            onStreamFinished: {
                if (root.focusedTitle !== "")
                    return;
                try {
                    root.focusedTitle = JSON.parse(idTitleSeedCollector.text).title ?? "";
                } catch (e) {
                    root.focusedTitle = "";
                }
            }
        }
    }

    Connections {
        target: Hyprland

        // Titles may contain commas, hence parse(2).
        function onRawEvent(event): void {
            if (event.name !== "activewindow")
                return;
            root.focusedTitle = event.parse(2)[1] ?? "";
        }
    }
}
