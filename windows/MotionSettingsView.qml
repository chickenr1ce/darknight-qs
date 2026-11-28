pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Layouts
import qs.components
import qs.config
import qs.services

SettingsSection {
    id: root

    key: "motion"
    title: qsTr("Motion")

    SettingsLabel {
        id: idMotionSearch

        section: root
        text: qsTr("Reduced motion")
    }

    SettingsLabel {
        id: idAnimationSearch

        section: root
        text: qsTr("Animation")
    }

    SettingsToggleRow {
        id: idMotionRow

        Layout.fillWidth: true

        visible: idMotionSearch.shown || idAnimationSearch.shown
        label: idMotionSearch.text
        hint: qsTr("Slides and scaling turn off; panel fades stay.")
        value: Globals.reducedMotion
        onToggled: Globals.reducedMotion = !Globals.reducedMotion
    }
}
