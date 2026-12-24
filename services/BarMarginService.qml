pragma Singleton

import QtQuick
import Quickshell
import qs.config
import qs.services
import "StateParsers.js" as StateParsers

Singleton {
    id: root

    readonly property var rows: [
        { key: "top", token: "barTopMargin", label: qsTr("Top margin"), hint: qsTr("Gap between the bar and the top of the screen."), max: Globals.barTopMarginMax },
        { key: "side", token: "barSideMargin", label: qsTr("Side margin"), hint: qsTr("Gap between the bar and the screen edges."), max: Globals.barSideMarginMax }
    ]

    StateFile {
        id: idMarginState

        name: "bar-margins"
        onParsed: text => root.applySettings(text)
    }

    function rowFor(key: string): var {
        return root.rows.find(row => row.key === key);
    }

    function valueFor(key: string): int {
        return Globals[root.rowFor(key).token];
    }

    // False when the value is no number or changes nothing.
    function applyMargin(key: string, value): bool {
        const row = root.rowFor(key);
        const next = Math.max(0, Math.min(row.max, Math.round(Number(value))));
        if (isNaN(next) || next === Globals[row.token])
            return false;
        Globals[row.token] = next;
        return true;
    }

    function setMargin(key: string, value): void {
        if (root.applyMargin(key, value))
            idMarginState.saveJson({ topMargin: Globals.barTopMargin, sideMargin: Globals.barSideMargin });
    }

    function applySettings(jsonText: string): void {
        const saved = StateParsers.parseBarMargins(jsonText);
        root.applyMargin("top", saved?.topMargin);
        root.applyMargin("side", saved?.sideMargin);
    }
}
