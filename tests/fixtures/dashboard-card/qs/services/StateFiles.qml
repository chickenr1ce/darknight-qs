pragma Singleton

import QtQuick

QtObject {
    id: root

    property var byName: ({})

    function register(file): void {
        root.byName[file.name] = file;
    }
}
