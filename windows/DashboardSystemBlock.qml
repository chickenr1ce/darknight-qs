pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import qs.services

Card {
    id: root

    component SystemSpec: RowLayout {
        id: idSystemSpec

        property string icon: ""
        property string label: ""
        property string value: ""

        spacing: Globals.fieldPadding

        Icon {
            visible: idSystemSpec.icon !== ""
            text: idSystemSpec.icon
            size: Globals.uiCaptionSize
            color: Colors.accent
        }

        Caption {
            id: idSystemSpecLabel

            visible: idSystemSpec.icon === ""
            text: idSystemSpec.label
        }

        Item {
            Layout.fillWidth: true
        }

        UiText {
            elide: Text.ElideRight
            text: idSystemSpec.value
            font.pixelSize: Globals.uiCaptionSize
            font.weight: Font.Medium
        }
    }

    RowLayout {
        Layout.fillWidth: true
        Layout.fillHeight: true

        spacing: Globals.rowSpacing

        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0

            spacing: Globals.fieldPadding

            SystemSpec {
                Layout.fillWidth: true

                icon: SystemInfo.distroGlyph
                value: SystemInfo.distro !== "" ? SystemInfo.distro : SystemInfo.osPrettyName || qsTr("Unknown")
            }

            SystemSpec {
                Layout.fillWidth: true

                label: qsTr("KRNL")
                value: SystemInfo.kernelText || qsTr("Unknown")
            }

            SystemSpec {
                Layout.fillWidth: true

                label: qsTr("WM")
                value: SystemInfo.compositor || qsTr("Unknown")
            }
        }

        Rectangle {
            Layout.preferredWidth: Globals.hairlineHeight
            Layout.fillHeight: true

            color: Colors.border
        }

        ColumnLayout {
            Layout.fillWidth: true
            Layout.minimumWidth: 0

            spacing: Globals.fieldPadding

            SystemSpec {
                Layout.fillWidth: true

                label: qsTr("SHELL")
                value: SystemInfo.shellText || qsTr("Unknown")
            }

            SystemSpec {
                Layout.fillWidth: true

                label: qsTr("UP")
                value: SystemInfo.uptimeText || qsTr("Unknown")
            }

            SystemSpec {
                Layout.fillWidth: true

                label: qsTr("PKGS")
                value: SystemInfo.packagesText || qsTr("Unknown")
            }
        }
    }
}
