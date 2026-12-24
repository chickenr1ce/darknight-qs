pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config

ColumnLayout {
    id: root

    property string label: ""
    property string hint: ""
    property bool value: false
    property bool locked: false

    signal toggled()

    spacing: Globals.spacing

    RowLayout {
        Layout.fillWidth: true

        spacing: Globals.rowSpacing

        UiText {
            Layout.fillWidth: true

            elide: Text.ElideRight
            text: root.label
        }

        ToggleSwitch {
            checked: root.value
            locked: root.locked
            accessibleName: root.label
            onToggled: root.toggled()
        }
    }

    HintText {
        id: idToggleHint

        Layout.fillWidth: true

        text: root.hint
        wrapMode: Text.WordWrap

        onTextChanged: idHintSwapAnimation.restart()
    }

    ParallelAnimation {
        id: idHintSwapAnimation

        NumberAnimation {
            target: idToggleHint
            property: "opacity"
            from: 0
            to: 1
            duration: Globals.hoverMs
            easing.type: Easing.OutQuad
        }
        NumberAnimation {
            target: idToggleHint
            property: "scale"
            from: 0.97
            to: 1
            duration: Globals.reducedMotion ? 0 : Globals.hoverMs
            easing.type: Easing.OutCubic
        }
    }
}
