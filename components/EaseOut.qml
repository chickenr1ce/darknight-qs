import QtQuick
import qs.config

// The shell's shared motion curve, off under reduced motion.
NumberAnimation {
    id: root

    property int ms: Globals.hoverMs

    duration: Globals.reducedMotion ? 0 : root.ms
    easing.type: Easing.BezierSpline
    easing.bezierCurve: Globals.easeOutCurve
}
