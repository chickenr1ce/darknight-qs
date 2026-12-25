import QtQuick
import Quickshell
import Quickshell.Io
import qs.services

// Installs a font while the shipped FontService runs; prints one line per check
// that fails and "done" at the end. Run by scripts/test-fonts.sh.
ShellRoot {
    id: root

    readonly property string family: Quickshell.env("FONT_FAMILY")

    function check(name: string, got, want): void {
        if (got !== want)
            console.log(`font service FAIL: ${name}: got ${got}, want ${want}`);
    }

    Process {
        id: idInstall

        command: ["cp", Quickshell.env("FONT_FILE"), Quickshell.env("FONT_DIR") + "/new font#1.ttf"]
        onExited: FontService.refresh()
    }

    Component.onCompleted: {
        root.check("absent before install", FontService.families.includes(root.family), false);
        idInstall.running = true;
    }

    Connections {
        target: FontService

        function onFamiliesChanged(): void {
            Qt.callLater(root.finish);
        }
    }

    Timer {
        interval: 10000
        running: true
        onTriggered: root.finish()
    }

    function finish(): void {
        root.check("listed after refresh", FontService.familiesFor("ui").includes(root.family), true);
        FontService.setFamily("ui", root.family);
        root.check("selectable", FontService.familyFor("ui"), root.family);
        console.log("font service done");
        Qt.quit();
    }
}
