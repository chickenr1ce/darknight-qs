pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.config
import qs.services

ColumnLayout {
    id: root

    property string key: ""
    property string title: ""
    property bool comingSoon: false
    property string filter: ""
    property var entries: []

    readonly property bool filtering: SettingsFilter.filtering(root.filter)
    readonly property var labels: root.entries.reduce((all, entry) => all.concat(entry.texts), [])

    spacing: Globals.spacing

    function addLabel(entry): void {
        root.entries = root.entries.concat([entry]);
    }

    function removeLabel(entry): void {
        root.entries = root.entries.filter(item => item !== entry);
    }
}
