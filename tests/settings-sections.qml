import QtQuick
import QtQuick.Layouts
import QtTest
import qs.components
import qs.services

// Drives the real components/SettingsSection.qml and SettingsLabel.qml with a
// probe section standing in for a settings view: every searchable label comes
// from a SettingsLabel, the rail search reads them off the section, and a row
// shows only through its label. Wired into scripts/test-settings.sh.
TestCase {
    id: root

    name: "SettingsSections"
    when: windowShown

    Window {
        width: 400
        height: 400
        visible: true

        SettingsSection {
            id: idProbe

            property var devices: ["Headset", "Speaker"]

            key: "probe"
            title: qsTr("Probe")

            SettingsLabel {
                id: idPowerSearch

                section: idProbe
                text: "Power"
            }

            SettingsLabel {
                id: idAliasSearch

                section: idProbe
                text: "Energy"
            }

            SettingsLabel {
                id: idGroupSearch

                section: idProbe
                text: "Paired devices"
            }

            SettingsLabel {
                id: idScreensSearch

                section: idProbe
                items: ["DP-1", "HDMI-A-1"]
            }

            Item {
                id: idPowerRow

                visible: idPowerSearch.shown || idAliasSearch.shown
                implicitHeight: 10
            }

            Item {
                id: idScreensRow

                visible: idScreensSearch.shown
                implicitHeight: 10
            }

            Repeater {
                id: idDeviceRows

                model: idProbe.devices

                delegate: Item {
                    id: idDeviceRow

                    required property string modelData

                    visible: idGroupSearch.shown || idDeviceSearch.shown
                    implicitHeight: 10

                    SettingsLabel {
                        id: idDeviceSearch

                        section: idProbe
                        text: idDeviceRow.modelData
                    }
                }
            }
        }
    }

    function shownRows(): int {
        let count = 0;
        for (let i = 0; i < idProbe.children.length; i++) {
            const child = idProbe.children[i];
            if (child.visible && child.implicitHeight > 0)
                count++;
        }
        return count;
    }

    function init(): void {
        idProbe.filter = "";
        idProbe.devices = ["Headset", "Speaker"];
    }

    function test_1_labels_come_from_the_declared_labels_and_rows(): void {
        compare(idProbe.labels.slice().sort().join(), "DP-1,Energy,HDMI-A-1,Headset,Paired devices,Power,Speaker");
    }

    function test_2_dynamic_labels_follow_the_rows(): void {
        idProbe.devices = ["Mouse"];
        compare(idProbe.labels.slice().sort().join(), "DP-1,Energy,HDMI-A-1,Mouse,Paired devices,Power");
        idProbe.devices = [];
        compare(idProbe.labels.includes("Mouse"), false);
    }

    function test_3_every_listed_label_reaches_a_visible_row(): void {
        const labels = idProbe.labels.slice();
        verify(labels.length > 0);
        for (const label of labels) {
            idProbe.filter = label;
            verify(SettingsFilter.sectionMatches(label, idProbe.title, idProbe.labels), "the rail finds " + label);
            verify(root.shownRows() > 0, "search '" + label + "' leaves the body empty");
        }
    }

    function test_4_a_query_narrows_the_body(): void {
        idProbe.filter = "pow";
        compare(root.shownRows(), 1);
        idProbe.filter = "head";
        compare(root.shownRows(), 1);
        idProbe.filter = "zzz";
        compare(root.shownRows(), 0);
        verify(!SettingsFilter.sectionMatches("zzz", idProbe.title, idProbe.labels));
    }

    function test_5_a_group_label_shows_every_member(): void {
        idProbe.filter = "paired";
        compare(root.shownRows(), 2);
    }

    function test_6_an_empty_query_shows_everything(): void {
        compare(root.shownRows(), 4);
        compare(idProbe.filtering, false);
    }

    function test_7_a_list_label_matches_each_item(): void {
        idProbe.filter = "hdmi";
        verify(idScreensSearch.shown);
        compare(idScreensSearch.shownAt(0), false);
        compare(idScreensSearch.shownAt(1), true);
    }
}
