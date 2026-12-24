pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import QtQuick.Shapes
import qs.config
import qs.components
import qs.services

PanelModule {
    id: root

    readonly property int barWidth: 4
    readonly property int barSpacing: 3
    readonly property int barMinHeight: 2
    readonly property int barBaselineLift: 2
    readonly property int centerOpticalNudge: 1
    readonly property int rowHeight: CavaService.maxMaxHeight + 2 * root.barBaselineLift
    readonly property int contentWidth: CavaService.barCount * (root.barWidth + root.barSpacing) - root.barSpacing
    // Indexed by CavaService.styleMode.
    readonly property var styles: [
        { mirrored: false, blocks: false },
        { mirrored: true, blocks: false },
        { mirrored: false, curve: true },
        { mirrored: false, blocks: true },
        { mirrored: true, curve: true },
        { mirrored: true, blocks: true }
    ]
    readonly property var style: root.styles[CavaService.styleMode]

    moduleKey: "cava"
    service: CavaService

    onWheelMoved: wheel => {
        const delta = wheel.angleDelta.y || wheel.angleDelta.x;
        if (delta !== 0)
            CavaService.cycleStyle(delta > 0 ? 1 : -1);
    }

    onClicked: mouse => {
        if (mouse.button === Qt.LeftButton)
            root.togglePanel();
    }

    // Only the shown module draws: every loaded bar or path re-evaluates on
    // every analyser frame. Bars are placed by hand for the same reason, since a
    // Layout re-runs on each height change; Math.round matches its pixel snap.
    Loader {
        Layout.preferredWidth: root.contentWidth
        Layout.preferredHeight: root.rowHeight

        active: root.shown
        sourceComponent: root.style.curve ? idCurveComponent : idBarsComponent
    }

    Component {
        id: idBarsComponent

        Item {
            Repeater {
                model: CavaService.barCount

                delegate: Rectangle {
                    required property int index
                    readonly property real slot: root.contentWidth / CavaService.barCount

                    x: root.style.blocks ? Math.round(index * slot) : index * (root.barWidth + root.barSpacing)
                    y: Math.round(root.style.mirrored
                        ? (root.rowHeight + root.centerOpticalNudge - height) / 2
                        : root.rowHeight - root.barBaselineLift - height)
                    width: root.style.blocks ? Math.round((index + 1) * slot) - x : root.barWidth
                    height: root.barDrawHeight(index)
                    radius: root.style.blocks ? 0 : 1
                    color: Colors.accent
                }
            }
        }
    }

    Component {
        id: idCurveComponent

        Shape {
            ShapePath {
                fillColor: Colors.accent
                strokeColor: Colors.accent
                strokeWidth: 1
                joinStyle: ShapePath.RoundJoin

                PathSvg {
                    path: root.style.mirrored ? root.ribbonPath() : root.wavePath()
                }
            }
        }
    }

    function barDrawHeight(i: int): real {
        return root.barMinHeight + (CavaService.levels[i] ?? 0) * (CavaService.maxHeight - root.barMinHeight);
    }

    function point(p: var): string {
        return p[0].toFixed(2) + " " + p[1].toFixed(2);
    }

    // Catmull-Rom through pts, as cubic Bézier segments.
    function curveSegments(pts: var): string {
        const at = i => pts[Math.max(0, Math.min(pts.length - 1, i))];
        let d = "";
        for (let i = 0; i < pts.length - 1; i++) {
            const [p0, p1, p2, p3] = [at(i - 1), at(i), at(i + 1), at(i + 2)];
            d += " C " + root.point([p1[0] + (p2[0] - p0[0]) / 6, p1[1] + (p2[1] - p0[1]) / 6])
                + " " + root.point([p2[0] - (p3[0] - p1[0]) / 6, p2[1] - (p3[1] - p1[1]) / 6])
                + " " + root.point(p2);
        }
        return d;
    }

    // One point per bar, `scale` of its height away from the baseline.
    function curvePoints(base: real, scale: real): var {
        const n = CavaService.barCount;
        return Array.from({ length: n }, (_, i) => [n > 1 ? i * root.contentWidth / (n - 1) : 0, base + scale * root.barDrawHeight(i)]);
    }

    function wavePath(): string {
        const base = root.rowHeight - root.barBaselineLift;
        const tops = root.curvePoints(base, -1);
        return "M 0 " + base + " L " + root.point(tops[0]) + root.curveSegments(tops) + " L " + root.contentWidth + " " + base + " Z";
    }

    function ribbonPath(): string {
        const tops = root.curvePoints(root.rowHeight / 2, -0.5);
        const bottoms = root.curvePoints(root.rowHeight / 2, 0.5).reverse();
        return "M " + root.point(tops[0]) + root.curveSegments(tops) + " L " + root.point(bottoms[0]) + root.curveSegments(bottoms) + " Z";
    }
}
