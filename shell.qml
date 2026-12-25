//@ pragma UseQApplication
pragma ComponentBehavior: Bound

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.config
import qs.components
import qs.dev
import qs.modules
import qs.windows
import qs.services
import "services/BarLayoutLogic.js" as BarLayoutLogic


ShellRoot {
    id: root

    Variants {
        model: Quickshell.screens

        // qmllint disable uncreatable-type
        PanelWindow {
            id: idPanelWindow

            required property ShellScreen modelData
            property string monitorName: modelData ? modelData.name : ""

            screen: modelData

            implicitHeight: Globals.barHeight + Globals.barTopMargin
            color: "transparent"

            // Hyprland hides a Top layer mapped before a fullscreen window but
            // draws a panel mapped after it, so a dashboard opened over a game
            // would hang from a missing bar. Overlay draws above fullscreen.
            WlrLayershell.layer: PanelGrab.shownScreens.includes(idPanelWindow.modelData) ? WlrLayer.Overlay : WlrLayer.Top

            Component.onCompleted: PanelGrab.registerBar(idPanelWindow)
            Component.onDestruction: PanelGrab.unregisterBar(idPanelWindow)

            anchors {
                top: true
                left: true
                right: true
            }

            Rectangle {
                id: idSlab

                anchors {
                    top: parent.top
                    left: parent.left
                    right: parent.right
                    topMargin: Globals.barTopMargin
                    leftMargin: Globals.barSideMargin
                    rightMargin: Globals.barSideMargin
                }

                height: Globals.barHeight
                radius: Globals.slabRadius
                color: Colors.background

                readonly property real leftClusterEdge: idBarModules.layout.leftEnd + Globals.slabEdgePadding
                readonly property real rightClusterEdge: idBarModules.layout.rightStart + Globals.slabEdgePadding

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    x: parent.width / 2 - idActiveWindow.width / 2 - Globals.barSpacing - width

                    width: 2
                    height: parent.height - 2 * Globals.hairlineVerticalInset
                    color: Colors.textSecondary
                    opacity: 0.5
                    visible: idActiveWindow.hasTitle && x >= idSlab.leftClusterEdge
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    x: parent.width / 2 + idActiveWindow.width / 2 + Globals.barSpacing

                    width: 2
                    height: parent.height - 2 * Globals.hairlineVerticalInset
                    color: Colors.textSecondary
                    opacity: 0.5
                    visible: idActiveWindow.hasTitle && x + width <= idSlab.rightClusterEdge
                }
            }

            Item {
                id: idBarModules

                readonly property var slots: [idClockSlot, idWorkspacesSlot, idTraySlot, idCavaSlot, idMediaSlot, idAudioSlot, idBatterySlot, idBrightnessSlot, idWifiSlot, idBluetoothSlot, idNotificationsSlot, idPowerSlot]
                readonly property var widths: idBarModules.measure(slot => slot.implicitWidth)
                readonly property var visibleMap: idBarModules.measure(slot => slot.shown)
                readonly property var dragGeometry: ({ widths: idBarModules.widths, visible: idBarModules.visibleMap, spacing: Globals.barSpacing, width: idBarModules.width })
                readonly property Item armedSlot: idBarModules.slots.find(slot => slot.armed) ?? null
                readonly property var layout: BarLayoutLogic.positions(BarLayoutService.previewOrder, idBarModules.widths, idBarModules.visibleMap, Globals.barSpacing, idBarModules.width)

                anchors {
                    fill: parent
                    leftMargin: Globals.slabInset
                    rightMargin: Globals.slabInset
                    topMargin: Globals.barTopMargin
                }

                BarDropPreview {
                    x: idBarModules.armedSlot !== null ? idBarModules.layoutX(idBarModules.armedSlot.key) : 0
                    width: idBarModules.armedSlot !== null ? idBarModules.armedSlot.width : 0
                    height: Globals.barHeight
                    active: idBarModules.armedSlot !== null
                }

                component ModuleSlot: BarSlot {
                    id: idModuleSlot

                    x: idBarModules.slotX(idModuleSlot)
                    dragGeometry: idBarModules.dragGeometry
                }

                ModuleSlot {
                    id: idClockSlot

                    key: "clock"

                    Clock {
                        monitorName: idPanelWindow.monitorName
                        triggerScreen: idPanelWindow.modelData
                    }
                }

                ModuleSlot {
                    id: idWorkspacesSlot

                    key: "workspaces"

                    Workspaces {
                        monitorName: idPanelWindow.monitorName
                        triggerScreen: idPanelWindow.modelData
                    }
                }

                ModuleSlot {
                    id: idTraySlot

                    key: "tray"

                    Tray {
                        monitorName: idPanelWindow.monitorName
                        triggerScreen: idPanelWindow.modelData
                    }
                }

                ModuleSlot {
                    id: idCavaSlot

                    key: "cava"

                    Cava {
                        monitorName: idPanelWindow.monitorName
                        triggerScreen: idPanelWindow.modelData
                    }
                }

                ModuleSlot {
                    id: idMediaSlot

                    key: "media"

                    Media {
                        monitorName: idPanelWindow.monitorName
                        triggerScreen: idPanelWindow.modelData
                    }
                }

                ModuleSlot {
                    id: idAudioSlot

                    key: "audio"

                    Audio {
                        monitorName: idPanelWindow.monitorName
                        triggerScreen: idPanelWindow.modelData
                    }
                }

                ModuleSlot {
                    id: idBatterySlot

                    key: "battery"

                    Battery {
                        monitorName: idPanelWindow.monitorName
                        triggerScreen: idPanelWindow.modelData
                    }
                }

                ModuleSlot {
                    id: idBrightnessSlot

                    key: "brightness"

                    Brightness {
                        monitorName: idPanelWindow.monitorName
                        triggerScreen: idPanelWindow.modelData
                    }
                }

                ModuleSlot {
                    id: idWifiSlot

                    key: "wifi"

                    Wifi {
                        monitorName: idPanelWindow.monitorName
                        triggerScreen: idPanelWindow.modelData
                    }
                }

                ModuleSlot {
                    id: idBluetoothSlot

                    key: "bluetooth"

                    Bluetooth {
                        monitorName: idPanelWindow.monitorName
                        triggerScreen: idPanelWindow.modelData
                    }
                }

                ModuleSlot {
                    id: idNotificationsSlot

                    key: "notifications"

                    Notifications {
                        monitorName: idPanelWindow.monitorName
                        triggerScreen: idPanelWindow.modelData
                    }
                }

                ModuleSlot {
                    id: idPowerSlot

                    key: "power"

                    PowerMenu {
                        monitorName: idPanelWindow.monitorName
                        triggerScreen: idPanelWindow.modelData
                    }
                }

                function measure(pick) {
                    const out = {};
                    for (let i = 0; i < idBarModules.slots.length; i++)
                        out[idBarModules.slots[i].key] = pick(idBarModules.slots[i]);
                    return out;
                }

                function defersDismissAt(x, y) {
                    for (let i = 0; i < idBarModules.slots.length; i++) {
                        const slot = idBarModules.slots[i];
                        if (slot.shown && !slot.moduleOwnsTrayMenu && x >= slot.x && x < slot.x + slot.width && y >= slot.y && y < slot.y + slot.height)
                            return true;
                    }
                    return false;
                }

                function layoutX(key) {
                    const x = idBarModules.layout.x[key];
                    return Number.isFinite(x) ? x : 0;
                }

                function slotX(slot) {
                    if (BarLayoutService.dragging && slot.armed)
                        return BarLayoutLogic.dragX(BarLayoutService.pointerX, slot.width, idBarModules.width);
                    return idBarModules.layoutX(slot.key);
                }
            }

            ActiveWindow {
                id: idActiveWindow

                triggerScreen: idPanelWindow.modelData
                // Leaves room for a hairline (spacing + 2 px) on each side.
                centerRoom: Math.max(0, Math.min(idSlab.width / 2 - idSlab.leftClusterEdge, idSlab.rightClusterEdge - idSlab.width / 2) - Globals.barSpacing - 2)

                anchors {
                    horizontalCenter: parent.horizontalCenter
                    verticalCenter: parent.verticalCenter
                    verticalCenterOffset: Globals.barTopMargin / 2
                }
            }

            MouseArea {
                id: idBarDismissArea

                anchors.fill: parent
                z: 100
                acceptedButtons: Qt.AllButtons
                onPressed: mouse => {
                    const point = idBarModules.mapFromItem(idBarDismissArea, mouse.x, mouse.y);
                    if (!idBarModules.defersDismissAt(point.x, point.y))
                        TrayMenuService.dismiss();
                    mouse.accepted = false;
                }
            }
        }
    }

    NotificationPopups {}

    VolumeOsd {}

    BrightnessOsd {}

    DashboardCenter {}

    NotificationCenter {}

    CalendarCenter {}

    CavaCenter {}

    AudioCenter {}

    BluetoothCenter {}

    BatteryCenter {}

    BrightnessCenter {}

    WifiCenter {}

    PowerCenter {}

    TrayMenu {}

    PolkitDialog {}

    WlSessionLock {
        locked: LockService.locked

        WlSessionLockSurface {
            color: Colors.background

            LockSurface {
                anchors.fill: parent
            }
        }
    }

    LockPreview {}

    DevProbe {}
}

