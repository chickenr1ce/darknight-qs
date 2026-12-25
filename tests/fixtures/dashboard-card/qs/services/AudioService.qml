pragma Singleton

import QtQuick

QtObject {
    id: root

    readonly property list<QtObject> sinks: []
}
