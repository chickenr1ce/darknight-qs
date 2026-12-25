pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config

RowLayout {
    id: root

    property string label: ""
    property alias options: idRowDropdown.options
    property alias currentIndex: idRowDropdown.currentIndex

    signal selected(int index)

    spacing: Globals.rowSpacing

    // As tall as the closed dropdown, so the label stays beside it when it opens.
    UiText {
        Layout.fillWidth: true
        Layout.alignment: Qt.AlignTop
        Layout.preferredHeight: idRowDropdown.triggerHeight

        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
        text: root.label
    }

    Dropdown {
        id: idRowDropdown

        accessibleName: root.label
        onSelected: index => root.selected(index)
    }
}
