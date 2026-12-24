import QtQuick
import qs.config

// The shell's shared hover and visibility fade.
NumberAnimation {
    id: root

    duration: Globals.hoverMs
    easing.type: Easing.OutQuad
}
