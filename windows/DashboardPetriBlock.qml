pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import qs.services
import "PetriLogic.js" as PetriLogic

Card {
    id: root

    readonly property int columns: Math.floor(idDish.width / Globals.petriCellSize)
    readonly property int rows: Math.floor(idDish.height / Globals.petriCellSize)
    property var cells: []
    // The cell under a drag, so that only entering a new one drops a patch.
    property int dropIndex: -1

    onColumnsChanged: root.reseed()
    onRowsChanged: root.reseed()
    onCellsChanged: idDish.requestPaint()

    Canvas {
        id: idDish

        Layout.fillWidth: true
        Layout.fillHeight: true

        readonly property real originX: Math.floor((idDish.width - root.columns * Globals.petriCellSize) / 2)
        readonly property real originY: Math.floor((idDish.height - root.rows * Globals.petriCellSize) / 2)
        readonly property color liveColor: Colors.text
        readonly property color trailColor: Colors.accent

        Accessible.role: Accessible.Graphic
        Accessible.name: qsTr("Petri dish")

        onLiveColorChanged: idDish.requestPaint()
        onTrailColorChanged: idDish.requestPaint()
        onPaint: {
            const ctx = idDish.getContext("2d");
            ctx.reset();
            const alive = PetriLogic.aliveLevel();
            for (let level = 1; level <= alive; level++) {
                ctx.globalAlpha = level === alive ? 1 : level / (2 * alive);
                ctx.fillStyle = level === alive ? idDish.liveColor : idDish.trailColor;
                for (let i = 0; i < root.cells.length; i++) {
                    if (root.cells[i] !== level)
                        continue;
                    ctx.fillRect(idDish.originX + i % root.columns * Globals.petriCellSize,
                        idDish.originY + Math.floor(i / root.columns) * Globals.petriCellSize,
                        Globals.petriCellSize - 1, Globals.petriCellSize - 1);
                }
            }
        }

        MouseArea {
            anchors.fill: parent

            cursorShape: Qt.CrossCursor
            onPressed: mouse => {
                root.dropIndex = -1;
                root.dropAt(mouse.x, mouse.y);
            }
            onPositionChanged: mouse => root.dropAt(mouse.x, mouse.y)
        }
    }

    Timer {
        id: idGenerationTimer

        interval: Globals.petriStepMs
        repeat: true
        running: root.visible && DashboardService.dashboardVisible && !Globals.reducedMotion && root.cells.length > 0
        onTriggered: root.advance()
    }

    function reseed(): void {
        root.cells = root.columns > 0 && root.rows > 0 ? PetriLogic.seed(root.columns, root.rows, Math.random) : [];
    }

    function advance(): void {
        let next = PetriLogic.step(root.cells, root.columns, root.rows);
        if (Math.random() < PetriLogic.feedChance(SystemMonitor.cpuUsagePercent))
            next = PetriLogic.dropPatch(next, root.columns, root.rows,
                Math.floor(Math.random() * root.columns), Math.floor(Math.random() * root.rows), Math.random);
        root.cells = next;
    }

    function dropAt(x: real, y: real): void {
        const column = Math.floor((x - idDish.originX) / Globals.petriCellSize);
        const row = Math.floor((y - idDish.originY) / Globals.petriCellSize);
        const index = row * root.columns + column;
        if (column < 0 || column >= root.columns || row < 0 || row >= root.rows || index === root.dropIndex)
            return;
        root.dropIndex = index;
        root.cells = PetriLogic.dropPatch(root.cells, root.columns, root.rows, column, row, Math.random);
    }
}
