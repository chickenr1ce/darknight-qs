pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config

ColumnLayout {
    id: root

    property string label: ""
    property string hint: ""
    property real from: 0
    property real to: 100
    property real stepSize: 1
    property real value: 0
    property bool disabled: false

    signal moved(real value)

    spacing: Globals.spacing

    RowLayout {
        Layout.fillWidth: true

        spacing: Globals.rowSpacing

        UiText {
            Layout.fillWidth: true

            elide: Text.ElideRight
            text: root.label
        }

        UiText {
            Layout.preferredWidth: idSliderValueMetrics.width

            horizontalAlignment: Text.AlignRight
            text: root.value
            color: Colors.textSubtle
            font.weight: Font.Medium
        }

        TextMetrics {
            id: idSliderValueMetrics

            text: String(root.to)

            font {
                family: Globals.uiFontFamily
                pixelSize: Globals.uiBodySize
                weight: Font.Medium
            }
        }
    }

    Slider {
        Layout.fillWidth: true

        from: root.from
        to: root.to
        stepSize: root.stepSize
        value: root.value
        disabled: root.disabled
        accessibleName: root.label
        onMoved: newValue => root.moved(newValue)
    }

    HintText {
        Layout.fillWidth: true

        text: root.hint
        wrapMode: Text.WordWrap
    }
}
