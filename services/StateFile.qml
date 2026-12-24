import QtQuick
import Quickshell
import Quickshell.Io

// A watched file under $XDG_STATE_HOME/quickshell (or the cache). parsed(text)
// fires for each load whose text is new, never for the shell's own save.
QtObject {
    id: root

    property string name: ""
    property bool inCache: false
    property string path: root.inCache
        ? `${Quickshell.env("XDG_CACHE_HOME") || Quickshell.env("HOME") + "/.cache"}/quickshell/${root.name}`
        : root.stateFile(root.name)
    property bool loading: false
    property bool loaded: false
    property string knownText
    property bool known: false

    readonly property string text: root.fileView.text()

    property FileView fileView: FileView {
        path: "file://" + root.path
        printErrors: false
        watchChanges: true
        onFileChanged: root.reload()
        onLoaded: root.applyLoaded()
        onLoadFailed: {
            root.loaded = true;
            if (!root.dirEnsured) {
                root.dirEnsured = true;
                root.mkdirProcess.running = true;
            }
        }
    }

    // A file in a missing folder cannot be watched, so the first failed load
    // makes the folder and tries again.
    property bool dirEnsured: false
    property Process mkdirProcess: Process {
        command: ["mkdir", "-p", root.path.slice(0, root.path.lastIndexOf("/"))]
        onExited: root.reload()
    }

    signal parsed(string text)

    function stateFile(fileName: string): string {
        return `${Quickshell.env("XDG_STATE_HOME") || Quickshell.env("HOME") + "/.local/state"}/quickshell/${fileName}`;
    }

    function reload(): void {
        root.fileView.reload();
    }

    function save(contents: string): void {
        if (!root.inCache && (root.loading || !root.loaded))
            return;
        if (root.known && contents === root.knownText)
            return;
        root.knownText = contents;
        root.known = true;
        root.fileView.setText(contents);
    }

    function saveJson(payload): void {
        root.save(JSON.stringify(payload) + "\n");
    }

    function applyLoaded(): void {
        root.loaded = true;
        const loaded = root.text;
        if (root.known && loaded === root.knownText)
            return;
        root.knownText = loaded;
        root.known = true;
        root.loading = true;
        root.parsed(loaded);
        root.loading = false;
    }
}
