pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import qs.config
import qs.services
import "Json.js" as Json
import "StateParsers.js" as StateParsers

Singleton {
    id: root

    readonly property var tabs: [
        { key: "dashboard", title: qsTr("Dashboard") },
        { key: "apps", title: qsTr("Apps") },
        { key: "performance", title: qsTr("Performance") },
        { key: "workspaces", title: qsTr("Workspaces") }
    ]

    readonly property var cards: [
        { key: "petri", title: qsTr("Petri dish") },
        { key: "volume", title: qsTr("Volume") }
    ]

    property alias dashboardVisible: idPanelState.visible
    property alias anchorScreen: idPanelState.anchorScreen
    property alias anchorCenterX: idPanelState.anchorCenterX

    property string activeTab: "dashboard"
    property bool keyboardOpened: false
    property bool ipcRequest: false
    property int junctionRadius: Globals.junctionRadiusDefault

    property string cardKey: "petri"

    onJunctionRadiusChanged: root.saveJunctionRadius()

    PanelState {
        id: idPanelState
    }

    StateFile {
        id: idJunctionState

        name: "dashboard-junction"
        onParsed: text => root.applyJunctionRadius(text)
    }

    StateFile {
        id: idCardState

        name: "dashboard-card"
        onParsed: text => root.cardKey = StateParsers.parseDashboardCard(text, root.cards.map(card => card.key)) || root.cardKey
    }

    IpcHandler {
        target: "dashboard"

        function toggle(): string {
            return root.fromIpc((screen, x) => root.toggleDashboardAt(screen, x));
        }

        function open(): string {
            return root.fromIpc((screen, x) => root.openDashboardAt(screen, x));
        }

        function close(): string {
            root.closeDashboardFromOutside();
            return "ok";
        }

        function apps(): string {
            return root.fromIpc((screen, x) => root.toggleTabAt("apps", screen, x));
        }

        function performance(): string {
            return root.fromIpc((screen, x) => root.toggleTabAt("performance", screen, x));
        }

        function settings(section: string): string {
            if (!SettingsService.sectionKeys.includes(section))
                return "error: no section " + (/^[a-z0-9-]{1,32}$/.test(section) ? section : "?");
            const reply = root.fromIpc((screen, x) => root.openSettingsAt(screen, x, section));
            return reply === "ok" ? "ok: " + section : reply;
        }
    }

    // Runs an open or toggle on the focused screen, marked as a keyboard request.
    function fromIpc(action): string {
        const screen = MonitorService.focusedScreen();
        if (screen === null)
            return "error: no screen";
        root.ipcRequest = true;
        action(screen, screen.width / 2);
        root.ipcRequest = false;
        return "ok";
    }

    function markOpenSource(): void {
        if (!root.dashboardVisible)
            root.keyboardOpened = root.ipcRequest;
    }

    function toggleDashboardAt(screen, centerX: real): void {
        root.markOpenSource();
        if (!root.dashboardVisible)
            root.activeTab = "dashboard";
        idPanelState.toggleAt(screen, centerX)
    }

    function openTabAt(key: string, screen, centerX: real): void {
        root.markOpenSource();
        root.activeTab = key;
        idPanelState.openAt(screen, centerX);
    }

    function openAppsAt(screen, centerX: real): void {
        root.openTabAt("apps", screen, centerX);
    }

    function openDashboardAt(screen, centerX: real): void {
        root.openTabAt("dashboard", screen, centerX);
    }

    function toggleTabAt(key: string, screen, centerX: real): void {
        if (!root.dashboardVisible)
            root.openTabAt(key, screen, centerX);
        else if (root.activeTab === key)
            idPanelState.toggle();
        else
            root.activeTab = key;
    }

    function selectTab(key: string): void {
        root.activeTab = key;
    }

    function openSettings(sectionKey: string): void {
        root.activeTab = "settings";
        SettingsService.requestSection(sectionKey);
    }

    function openSettingsAt(screen, centerX: real, sectionKey: string): void {
        SettingsService.requestSection(sectionKey);
        root.openTabAt("settings", screen, centerX);
    }

    function close(): void {
        idPanelState.visible = false;
    }

    function closeDashboardFromOutside(): void {
        idPanelState.closeFromOutside()
    }

    function setCard(key: string): void {
        if (!root.cards.some(card => card.key === key))
            return;
        root.cardKey = key;
        idCardState.saveJson({ card: key });
    }

    function setJunctionRadius(value): void {
        const radius = Math.round(Number(value));
        if (!isNaN(radius))
            root.junctionRadius = Math.max(0, Math.min(Globals.junctionRadiusMax, radius));
    }

    function applyJunctionRadius(jsonText: string): void {
        root.setJunctionRadius(Json.object(jsonText)?.junctionRadius);
    }

    function saveJunctionRadius(): void {
        idJunctionState.saveJson({ junctionRadius: root.junctionRadius });
    }
}
