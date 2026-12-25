pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.services
import "FontLogic.js" as FontLogic
import "StateParsers.js" as StateParsers

Singleton {
    id: root

    property int scanRevision: 0

    readonly property var startupFamilies: Qt.fontFamilies()
    readonly property var families: root.readFamilies(root.scanRevision)
    readonly property var iconFamilies: root.families.filter(family => family.includes("Nerd Font"))

    // token is the Globals property a role drives, saved its key in the state file.
    readonly property var roles: [
        { key: "ui", token: "uiFontFamily", saved: "uiFamily", label: qsTr("Interface"), hint: qsTr("Dashboard, notifications, and settings text.") },
        { key: "mono", token: "fontFamily", saved: "monoFamily", label: qsTr("Bar"), hint: qsTr("Clock, media, and workspace labels in the bar.") },
        { key: "icon", token: "iconFontFamily", saved: "iconFamily", label: qsTr("Icons"), hint: qsTr("Nerd Font glyphs for every icon in the shell.") }
    ]

    readonly property var scales: [0.9, 1, 1.1, 1.25, 1.5]

    StateFile {
        id: idFontState

        name: "font-settings"
        onParsed: text => root.applySettings(text)
    }

    QueuedProcess {
        id: idFontScan

        command: ["fc-list", "-f", "%{family}\t%{file}\n"]
        onDone: ok => {
            if (ok)
                root.applyScan(idFontScan.text);
        }
    }

    Instantiator {
        id: idAddedFonts

        model: []

        delegate: FontLoader {
            required property string modelData

            source: FontLogic.fileUrl(modelData)
        }
    }

    function readFamilies(revision: int): var {
        return [...new Set(Qt.fontFamilies())].sort((a, b) => a.localeCompare(b));
    }

    // Qt reads the installed fonts once per process, so newer ones are loaded
    // by file.
    function refresh(): void {
        idFontScan.request();
    }

    function applyScan(text: string): void {
        const files = FontLogic.missingFiles(text, root.startupFamilies);
        if (StateParsers.sameStringList(files, idAddedFonts.model))
            return;
        idAddedFonts.model = files;
        root.scanRevision += 1;
    }

    function familiesFor(key: string): var {
        return key === "icon" ? root.iconFamilies : root.families;
    }

    function familyFor(key: string): string {
        return Globals[root.roles.find(role => role.key === key).token];
    }

    function setFamily(key: string, family: string): void {
        const role = root.roles.find(role => role.key === key);
        if (!role || family === Globals[role.token] || !root.familiesFor(key).includes(family))
            return;
        Globals[role.token] = family;
        root.save();
    }

    function setScale(scale: real): void {
        if (scale === Globals.uiScale || !root.scales.includes(scale))
            return;
        Globals.uiScale = scale;
        root.save();
    }

    function save(): void {
        idFontState.saveJson({ uiFamily: Globals.uiFontFamily, monoFamily: Globals.fontFamily, iconFamily: Globals.iconFontFamily, uiScale: Globals.uiScale });
    }

    function applySettings(jsonText: string): void {
        const saved = StateParsers.parseFontSettings(jsonText) ?? {};
        for (const role of root.roles) {
            if (root.familiesFor(role.key).includes(saved[role.saved]))
                Globals[role.token] = saved[role.saved];
        }
        if (root.scales.includes(saved.uiScale))
            Globals.uiScale = saved.uiScale;
    }
}
