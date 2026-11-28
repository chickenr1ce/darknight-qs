pragma Singleton

import QtQuick
import Quickshell

Singleton {
    id: root

    property string targetSection: ""
    property var sectionKeys: []

    function requestSection(sectionKey: string): void {
        root.targetSection = sectionKey;
    }
}
