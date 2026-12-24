pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config

ColumnLayout {
    id: root

    property string label: ""
    property string hint: ""
    property string value: ""

    signal edited(string text)

    spacing: Globals.spacing

    UiText {
        Layout.fillWidth: true

        elide: Text.ElideRight
        text: root.label
    }

    InputField {
        id: idTextInput

        Layout.fillWidth: true

        onEditingFinished: {
            root.edited(idTextInput.text);
            idTextInput.input.focus = false;
        }

        Binding {
            target: idTextInput
            property: "text"
            value: root.value
            when: !idTextInput.input.activeFocus
            restoreMode: Binding.RestoreNone
        }
    }

    HintText {
        Layout.fillWidth: true

        text: root.hint
        wrapMode: Text.WordWrap
    }
}
