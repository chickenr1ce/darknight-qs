import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config

RowLayout {
    id: root

    property string label: ""
    property string primaryText: ""
    property string secondaryText: ""
    property color secondaryColor: Colors.textSubtle
    property string extraText: ""
    property bool extraMarked: false
    property list<real> values
    property list<real> valuesBelow
    property list<real> valuesOver
    property real maxValue: 100
    property int windowSamples: 2
    property bool live: true

    spacing: Globals.rowSpacing

    ColumnLayout {
        Layout.preferredWidth: Globals.performanceGutterWidth
        Layout.fillWidth: false

        spacing: 0

        RowLayout {
            Layout.fillWidth: true

            spacing: Globals.rowSpacing

            UiText {
                text: root.label
                color: Colors.textSubtle
            }

            UiText {
                Layout.fillWidth: true

                horizontalAlignment: Text.AlignRight
                elide: Text.ElideRight
                text: root.primaryText

                font {
                    pixelSize: Globals.uiCaptionSize
                    weight: Font.Medium
                    features: ({ "tnum": 1 })
                }
            }
        }

        UiText {
            Layout.fillWidth: true

            horizontalAlignment: Text.AlignRight
            elide: Text.ElideRight
            text: root.secondaryText
            color: root.secondaryColor
            font.pixelSize: Globals.uiCaptionSize
            font.features: ({ "tnum": 1 })
        }

        RowLayout {
            Layout.fillWidth: true

            visible: root.extraText !== ""
            spacing: Globals.fieldPadding

            Item {
                Layout.fillWidth: true
            }

            Rectangle {
                Layout.preferredWidth: Globals.panelPadding
                Layout.preferredHeight: Globals.hairlineHeight

                visible: root.extraMarked
                color: Colors.text
            }

            UiText {
                text: root.extraText
                color: Colors.textSubtle
                font.pixelSize: Globals.uiCaptionSize
                font.features: ({ "tnum": 1 })
            }
        }
    }

    PerformanceGraph {
        Layout.fillWidth: true
        Layout.preferredHeight: Globals.performanceLaneHeight

        values: root.values
        valuesBelow: root.valuesBelow
        valuesOver: root.valuesOver
        maxValue: root.maxValue
        windowSamples: root.windowSamples
        live: root.live
    }
}
