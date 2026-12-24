pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.services
import "ThemeParsers.js" as ThemeParsers

Singleton {
    id: root

    readonly property string themeRoot: (Quickshell.env("XDG_DATA_HOME") || (Quickshell.env("HOME") + "/.local/share")) + "/quickshell/themes"
    readonly property string colorsPath: root.themePathAllowed(root.activeTheme) ? root.themeRoot + "/" + root.activeTheme + "/colors.toml" : ""

    readonly property string defaultThemeName: "darknight"
    property string activeTheme: ""
    property bool selectionKnown: false
    property bool targetsLoaded: false
    property bool paletteResolved: false
    property var themeTargetEnabled: ({})
    readonly property var themeTargets: [
        { key: "hyprland", title: qsTr("Hyprland borders") },
        { key: "kitty", title: qsTr("kitty") },
        { key: "hyprlock", title: qsTr("hyprlock") },
        { key: "starship", title: qsTr("starship") },
        { key: "yazi", title: qsTr("yazi") },
        { key: "btop", title: qsTr("btop") },
        { key: "firefox", title: qsTr("Firefox") },
        { key: "vencord", title: qsTr("Vencord") },
        { key: "spicetify", title: qsTr("Spicetify") }
    ]
    readonly property var themeTargetKeys: root.themeTargets.map(target => target.key)
    readonly property string enabledThemeTargetKeys: root.themeTargetKeys.filter(key => root.isThemeTargetEnabled(key)).join(",")

    property bool catalogReady: false
    property var catalog: []
    readonly property string activeDisplayName: root.catalogEntry(root.activeTheme)?.displayName ?? ""

    readonly property var backgroundList: idBackground.list
    readonly property string currentBackgroundName: idBackground.currentName
    readonly property string backgroundPath: idBackground.currentPath !== "" ? idBackground.currentPath : idBackground.appliedPath

    property bool colorsTrusted: false
    property string statPath: ""

    // The parsed colors.toml of the active theme, keyed as in the file, or null
    // while there is none. Colors.qml maps it to the shell's tokens.
    property var palette: null
    readonly property bool hasPalette: root.palette !== null
    // The scan resolves mode through the `light.mode` marker and luminance,
    // which the parser cannot see. Prefer it once the catalog has an entry.
    readonly property string mode: root.hasPalette ? root.catalogEntry(root.activeTheme)?.mode || root.palette.mode : ""
    readonly property string renderPaletteJson: root.hasPalette ? JSON.stringify(Object.assign({}, root.palette, { mode: root.mode })) : ""

    onActiveThemeChanged: {
        idBackground.refresh(root.backgroundDirFor(root.activeTheme));
        root.reloadPalette();
        root.saveSelection();
    }
    onThemeTargetEnabledChanged: {
        idTargetsState.save(ThemeParsers.serializeTargets(root.themeTargetEnabled, root.themeTargetKeys));
        Qt.callLater(root.renderDesktop);
    }
    onRenderPaletteJsonChanged: root.markPaletteResolved()
    Component.onCompleted: root.refresh()

    StateFile {
        id: idThemeState

        name: "theme"
        onParsed: text => root.applySelection(text)
        onLoadedChanged: Qt.callLater(root.applyDefaultTheme)
    }

    StateFile {
        id: idTargetsState

        name: "theme-targets"
        onParsed: text => root.applyTargets(text)
        onLoadedChanged: {
            root.targetsLoaded = true;
            Qt.callLater(root.renderDesktop);
        }
    }

    QueuedProcess {
        id: idCatalogRun

        command: ["sh", Quickshell.shellDir + "/scripts/theme-catalog-scan.sh", root.themeRoot, String(ThemeParsers.themeMaxBytes())]
        onDone: {
            root.catalog = ThemeParsers.parseCatalog(idCatalogRun.text, root.themeRoot);
            root.catalogReady = true;
            root.reconcileActiveTheme();
            root.applyDefaultTheme();
            if (root.activeTheme === "")
                root.markPaletteResolved();
        }
    }

    QueuedProcess {
        id: idStatRun

        command: ["stat", "-c", "%f|%s", root.colorsPath]
        // A theme reset may have emptied colorsPath since the request queued.
        prepare: path => {
            root.statPath = path;
            return root.colorsPath !== "";
        }
        onDone: root.applyStat(idStatRun.text)
    }

    QueuedProcess {
        id: idRenderRun

        command: ["sh", Quickshell.shellDir + "/scripts/render-theme.sh", root.renderPaletteJson, root.enabledThemeTargetKeys]
        prepare: () => {
            if (!root.paletteResolved || !root.targetsLoaded)
                return false;
            idBackground.applyCurrent();
        }
        onDone: ok => {
            if (!ok)
                console.warn("ThemeService: render-theme.sh failed: " + idRenderRun.errorText);
        }
    }

    ThemeBackground {
        id: idBackground

        theme: root.activeTheme
        dir: root.backgroundDirFor(root.activeTheme)
        onMemoryJsonChanged: root.saveSelection()
    }

    FileView {
        id: idPaletteFile

        path: root.colorsTrusted && root.colorsPath !== "" ? "file://" + root.colorsPath : ""
        watchChanges: true
        printErrors: false
        onLoaded: {
            root.palette = ThemeParsers.parseColors(idPaletteFile.text());
            root.markPaletteResolved();
        }
        onLoadFailed: root.dropPalette()
        onFileChanged: root.reloadPalette()
    }

    IpcHandler {
        target: "theme"

        function refresh(): string {
            root.refresh();
            root.reloadPalette();
            return "ok: refreshed";
        }

        function list(): string {
            return root.catalog.map(theme => `${theme.name === root.activeTheme ? "*" : " "} ${theme.name} (${theme.mode})`).join("\n");
        }

        function current(): string {
            return root.activeTheme;
        }

        function set(name: string): string {
            if (name !== root.activeTheme && !root.selectTheme(name))
                return "error: no theme named " + ThemeParsers.displaySafe(name);
            return "ok: " + name;
        }

        function background(file: string): string {
            return root.selectBackground(file);
        }
    }

    function refresh(): void {
        idBackground.refresh(root.backgroundDirFor(root.activeTheme));
        idCatalogRun.request();
    }

    function catalogEntry(name: string): var {
        return root.catalog.find(theme => theme.name === name) ?? null;
    }

    function hasTheme(name: string): bool {
        return root.catalogEntry(name) !== null;
    }

    function themePathAllowed(theme: string): bool {
        return theme !== "" && (!root.catalogReady || root.hasTheme(theme));
    }

    function backgroundDirFor(theme: string): string {
        return root.themePathAllowed(theme) ? root.themeRoot + "/" + theme + "/backgrounds" : "";
    }

    function applySelection(jsonText: string): void {
        const selection = ThemeParsers.parseSelection(jsonText);
        root.selectionKnown = ThemeParsers.isSelectionObject(jsonText);
        const hadTheme = root.activeTheme !== "";
        idBackground.memoryJson = JSON.stringify(selection.backgrounds);
        root.activeTheme = selection.theme;
        root.reconcileActiveTheme();
        if (root.activeTheme === "" && !hadTheme)
            root.reloadPalette();
    }

    function saveSelection(): void {
        idThemeState.save(ThemeParsers.serializeSelection(root.activeTheme, idBackground.memoryJson));
    }

    function reconcileActiveTheme(): void {
        if (root.catalogReady && !root.hasTheme(root.activeTheme))
            root.activeTheme = "";
    }

    function applyDefaultTheme(): void {
        if (!idThemeState.loaded || root.selectionKnown || root.activeTheme !== "")
            return;
        if (root.hasTheme(root.defaultThemeName))
            root.selectTheme(root.defaultThemeName);
    }

    function selectTheme(name: string): bool {
        if (name === root.activeTheme || !root.hasTheme(name))
            return false;
        root.activeTheme = name;
        return true;
    }

    function selectBackground(file: string): string {
        return idBackground.select(file);
    }

    function isThemeTargetEnabled(key: string): bool {
        return root.themeTargetEnabled[key] !== false;
    }

    function setThemeTargetEnabled(key: string, enabled: bool): void {
        if (root.themeTargetKeys.includes(key) && root.isThemeTargetEnabled(key) !== enabled)
            root.themeTargetEnabled = Object.assign({}, root.themeTargetEnabled, { [key]: enabled });
    }

    function applyTargets(jsonText: string): void {
        const next = ThemeParsers.parseTargets(jsonText, root.themeTargetKeys);
        if (root.themeTargetKeys.some(key => next[key] !== root.isThemeTargetEnabled(key)))
            root.themeTargetEnabled = next;
    }

    function markPaletteResolved(): void {
        root.paletteResolved = true;
        Qt.callLater(root.renderDesktop);
    }

    function renderDesktop(): void {
        if (root.paletteResolved && root.targetsLoaded)
            idRenderRun.request();
    }

    function dropPalette(): void {
        root.colorsTrusted = false;
        root.palette = null;
        root.markPaletteResolved();
    }

    function reloadPalette(): void {
        if (root.activeTheme === "") {
            root.dropPalette();
            return;
        }
        root.colorsTrusted = false;
        root.palette = null;
        Qt.callLater(root.statPalette);
    }

    function statPalette(): void {
        if (root.colorsPath !== "")
            idStatRun.request(root.colorsPath);
    }

    function applyStat(output: string): void {
        if (root.statPath === root.colorsPath && ThemeParsers.isTrustedStat(output))
            root.colorsTrusted = true;
        else
            root.dropPalette();
    }
}
