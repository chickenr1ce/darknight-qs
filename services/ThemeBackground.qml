import QtQuick
import Quickshell
import qs.services
import "ThemeParsers.js" as ThemeParsers

QtObject {
    id: root

    property string theme: ""
    property string dir: ""
    property string memoryJson: "{}"

    readonly property var list: ThemeParsers.parseBackgroundList(root.listText, root.listDir)
    readonly property string currentName: ThemeParsers.currentBackgroundName(root.list, ThemeParsers.rememberedBackground(root.memoryJson, root.theme))
    readonly property string currentPath: ThemeParsers.backgroundEntry(root.list, root.currentName)?.path ?? ""

    property string appliedPath: ""
    property string listText: ""
    property string listDir: ""
    property string scanDir: ""

    readonly property QueuedProcess scanRun: QueuedProcess {
        id: idScanRun

        prepare: dir => {
            root.clearList();
            root.scanDir = dir;
            return ["sh", Quickshell.shellDir + "/scripts/theme-backgrounds-scan.sh", dir, String(ThemeParsers.backgroundMaxBytes())];
        }
        onDone: root.applyBackgroundScan(idScanRun.text)
    }

    readonly property QueuedProcess applyRun: QueuedProcess {
        id: idApplyRun

        // An empty background list has nothing to retry.
        maxRetries: root.currentPath !== "" ? 5 : 0
        retryMs: 2000
        prepare: path => {
            if (!ThemeParsers.backgroundApplyNeeded(path, root.appliedPath))
                return false;
            root.appliedPath = path;
            return ["awww", "img", path];
        }
        onDone: ok => {
            if (!ok && root.currentPath !== "")
                root.appliedPath = "";
        }
    }

    function clearList(): void {
        root.listText = "";
        root.listDir = "";
    }

    function refresh(dir: string): void {
        root.clearList();
        idApplyRun.resetAttempts();
        if (dir !== "")
            idScanRun.request(dir);
    }

    function applyCurrent(): void {
        root.apply(root.currentPath);
    }

    function select(file: string): string {
        const selection = ThemeParsers.selectBackground(root.memoryJson, root.theme, file, root.list);
        root.memoryJson = selection.memoryJson;
        root.apply(selection.path);
        return selection.message;
    }

    function applyBackgroundScan(output: string): void {
        if (!ThemeParsers.backgroundScanCurrent(root.scanDir, root.dir))
            return;
        root.listDir = root.scanDir;
        root.listText = output;
        root.applyCurrent();
    }

    function apply(path: string): void {
        if (path !== "")
            idApplyRun.request(path);
    }
}
