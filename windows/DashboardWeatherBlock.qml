pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import qs.services

Card {
    id: root

    // Keeps the city and temperature in place as the forecast changes.
    WidestText {
        id: idHeroIcon

        texts: [Icons.weatherSunny, Icons.weatherCloudy, Icons.weatherFog, Icons.weatherRainy, Icons.weatherSnowy, Icons.weatherStorm]

        font {
            family: Globals.iconFontFamily
            pixelSize: Globals.uiDisplaySize
        }
    }

    component WeatherMetric: RowLayout {
        id: idWeatherMetric

        property string label: ""
        property string value: ""
        property string rangeLo: ""

        spacing: Globals.fieldPadding

        Caption {
            text: idWeatherMetric.label
        }

        Item {
            Layout.fillWidth: true
        }

        RowLayout {
            spacing: Globals.fieldPadding

            UiText {
                text: idWeatherMetric.value

                font {
                    pixelSize: Globals.uiCaptionSize
                    weight: Font.Medium
                    features: ({ "tnum": 1 })
                }
            }

            UiText {
                visible: idWeatherMetric.rangeLo !== ""
                text: qsTr("/")
                color: Colors.textSecondary
                font.pixelSize: Globals.uiCaptionSize
            }

            HintText {
                visible: idWeatherMetric.rangeLo !== ""
                elide: Text.ElideRight
                text: idWeatherMetric.rangeLo
                font.features: ({ "tnum": 1 })
            }
        }
    }

    RowLayout {
        id: idWeatherRow

        Layout.fillWidth: true
        Layout.fillHeight: true

        spacing: Globals.rowSpacing

        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.maximumWidth: Math.max(0, idWeatherRow.width - idWeatherMetrics.implicitWidth - Globals.hairlineHeight - 2 * Globals.rowSpacing)

            spacing: Globals.fieldPadding

            RowLayout {
                Layout.fillWidth: true

                spacing: Globals.fieldPadding

                Icon {
                    Layout.preferredWidth: idHeroIcon.widest

                    text: Icons.location
                    size: Globals.uiCaptionSize
                    color: Colors.textSubtle
                }

                UiText {
                    id: idWeatherCity

                    Layout.fillWidth: true

                    leftPadding: Globals.spacing
                    elide: Text.ElideRight
                    maximumLineCount: 1
                    text: WeatherService.stale ? qsTr("%1 · Stale").arg(WeatherService.city) : WeatherService.city
                    color: Colors.textSubtle
                    font.pixelSize: Globals.uiCaptionSize
                    font.weight: Font.Medium
                }
            }

            RowLayout {
                Layout.fillWidth: true

                spacing: Globals.spacing

                Icon {
                    Layout.preferredWidth: idHeroIcon.widest

                    text: WeatherService.glyph
                    size: Globals.uiDisplaySize
                    color: Colors.accent
                }

                UiText {
                    id: idWeatherTemp

                    Layout.fillWidth: true

                    leftPadding: Globals.fieldPadding
                    horizontalAlignment: Text.AlignHCenter
                    elide: Text.ElideRight
                    text: WeatherService.tempText || qsTr("—")

                    font {
                        pixelSize: Globals.uiDisplaySize
                        weight: Font.DemiBold
                        features: ({ "tnum": 1 })
                    }
                }
            }
        }

        Rectangle {
            Layout.preferredWidth: Globals.hairlineHeight
            Layout.fillHeight: true

            color: Colors.border
        }

        ColumnLayout {
            id: idWeatherMetrics

            Layout.fillWidth: true
            Layout.minimumWidth: 0

            spacing: Globals.listSpacing

            WeatherMetric {
                Layout.fillWidth: true

                label: qsTr("RAIN")
                value: WeatherService.precipText || qsTr("—")
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: Globals.hairlineHeight

                color: Colors.border
            }

            WeatherMetric {
                Layout.fillWidth: true

                label: qsTr("RANGE")
                value: WeatherService.highText || qsTr("—")
                rangeLo: WeatherService.lowText || qsTr("—")
            }
        }
    }
}
