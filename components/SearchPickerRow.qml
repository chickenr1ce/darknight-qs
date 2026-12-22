pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import "SearchPickerLogic.js" as SearchPickerLogic

ColumnLayout {
    id: root

    property string label: ""
    property string hint: ""
    property string value: ""
    property string placeholder: qsTr("Search…")
    property string accessibleName: root.label
    property var options: []
    property bool expanded: false
    property int maxResults: 40
    property Item returnFocusItem: null

    readonly property string query: idPickerSearch.text.trim()
    readonly property var results: SearchPickerLogic.filter(root.options, root.query, root.maxResults)

    signal selected(string option)

    spacing: Globals.spacing

    RowLayout {
        id: idPickerRow

        Layout.fillWidth: true

        spacing: Globals.rowSpacing

        Text {
            id: idPickerLabel

            Layout.alignment: Qt.AlignVCenter

            textFormat: Text.PlainText
            elide: Text.ElideRight
            text: root.label
            color: Colors.text

            font {
                family: Globals.uiFontFamily
                pixelSize: Globals.uiBodySize
            }
        }

        Text {
            id: idPickerValue

            Layout.fillWidth: true
            Layout.minimumWidth: 0
            Layout.alignment: Qt.AlignVCenter

            horizontalAlignment: Text.AlignRight
            textFormat: Text.PlainText
            elide: Text.ElideRight
            text: root.value
            color: Colors.textSubtle

            font {
                family: Globals.uiFontFamily
                pixelSize: Globals.uiBodySize
                weight: Font.Medium
            }
        }

        PillButton {
            id: idPickerToggle

            Layout.alignment: Qt.AlignVCenter

            highlighted: root.expanded
            text: root.expanded ? qsTr("Close") : qsTr("Change")
            accessibleName: root.accessibleName
            onClicked: root.toggle()
        }
    }

    Text {
        id: idPickerHint

        Layout.fillWidth: true

        visible: root.hint !== "" && !root.expanded
        textFormat: Text.PlainText
        text: root.hint
        color: Colors.textSubtle
        wrapMode: Text.WordWrap

        font {
            family: Globals.uiFontFamily
            pixelSize: Globals.uiCaptionSize
        }
    }

    Rectangle {
        id: idPickerSearchField

        Layout.fillWidth: true
        Layout.preferredHeight: idPickerSearch.implicitHeight + 2 * Globals.fieldPadding

        visible: root.expanded
        radius: Globals.pillRadius
        color: Colors.cardSecondary
        border.width: Globals.hairlineHeight
        border.color: idPickerSearch.activeFocus ? Colors.accent : Colors.border

        TextInput {
            id: idPickerSearch

            anchors.fill: parent
            anchors.margins: Globals.fieldPadding

            enabled: idPickerSearchField.visible
            clip: true
            color: Colors.text
            selectByMouse: true

            font {
                family: Globals.uiFontFamily
                pixelSize: Globals.uiBodySize
            }

            Text {
                anchors.fill: parent

                verticalAlignment: Text.AlignVCenter
                visible: idPickerSearch.text === ""

                textFormat: Text.PlainText
                elide: Text.ElideRight
                text: root.placeholder
                color: Colors.textSubtle

                font {
                    family: Globals.uiFontFamily
                    pixelSize: Globals.uiBodySize
                }
            }
        }
    }

    Repeater {
        id: idPickerResults

        model: root.expanded ? root.results : []

        delegate: NavItem {
            id: idPickerResult

            Layout.fillWidth: true

            required property string modelData

            text: idPickerResult.modelData
            active: idPickerResult.modelData === root.value
            onClicked: {
                root.selected(idPickerResult.modelData);
                root.collapse();
            }
        }
    }

    Text {
        id: idPickerMore

        Layout.fillWidth: true

        visible: root.expanded && root.results.length === root.maxResults && root.options.length > root.maxResults
        textFormat: Text.PlainText
        text: qsTr("Showing first %1 — keep typing to narrow.").arg(root.results.length)
        color: Colors.textSubtle

        font {
            family: Globals.uiFontFamily
            pixelSize: Globals.uiCaptionSize
        }
    }

    Text {
        id: idPickerEmpty

        Layout.fillWidth: true

        visible: root.expanded && root.results.length === 0
        textFormat: Text.PlainText
        text: qsTr("No match")
        color: Colors.textSubtle

        font {
            family: Globals.uiFontFamily
            pixelSize: Globals.uiCaptionSize
        }
    }

    function toggle(): void {
        if (root.expanded) {
            root.collapse();
            return;
        }
        root.returnFocusItem = root.Window.activeFocusItem;
        root.expanded = true;
        idPickerSearch.forceActiveFocus();
    }

    function collapse(): void {
        if (idPickerSearch.activeFocus && root.returnFocusItem)
            root.returnFocusItem.forceActiveFocus();
        root.returnFocusItem = null;
        root.expanded = false;
        idPickerSearch.clear();
    }
}
