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
        Layout.fillWidth: true

        spacing: Globals.rowSpacing

        UiText {
            elide: Text.ElideRight
            text: root.label
        }

        UiText {
            Layout.fillWidth: true

            horizontalAlignment: Text.AlignRight
            elide: Text.ElideRight
            text: root.value
            color: Colors.textSubtle
            font.weight: Font.Medium
        }

        PillButton {
            highlighted: root.expanded
            text: root.expanded ? qsTr("Close") : qsTr("Change")
            accessibleName: root.accessibleName
            onClicked: root.toggle()
        }
    }

    HintText {
        Layout.fillWidth: true

        visible: root.hint !== "" && !root.expanded
        text: root.hint
        wrapMode: Text.WordWrap
    }

    InputField {
        id: idPickerSearch

        Layout.fillWidth: true

        visible: root.expanded
        input.enabled: idPickerSearch.visible
        placeholder: root.placeholder
        holdPlaceholder: true
    }

    Repeater {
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

    HintText {
        Layout.fillWidth: true

        visible: root.expanded && root.results.length === root.maxResults && root.options.length > root.maxResults
        text: qsTr("Showing first %1 — keep typing to narrow.").arg(root.results.length)
    }

    HintText {
        Layout.fillWidth: true

        visible: root.expanded && root.results.length === 0
        text: qsTr("No match")
    }

    function toggle(): void {
        if (root.expanded) {
            root.collapse();
            return;
        }
        root.returnFocusItem = root.Window.activeFocusItem;
        root.expanded = true;
        idPickerSearch.focusInput();
    }

    function collapse(): void {
        if (idPickerSearch.input.activeFocus && root.returnFocusItem)
            root.returnFocusItem.forceActiveFocus();
        root.returnFocusItem = null;
        root.expanded = false;
        idPickerSearch.input.clear();
    }
}
