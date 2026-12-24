import Quickshell
import qs.services

// Base for every service that owns a bar panel: the panel's open state, the
// bar module it hangs under, and the two calls its IPC target forwards.
Singleton {
    id: root

    readonly property PanelState panelState: PanelState {}
    readonly property BarAnchor barAnchor: BarAnchor {}
    readonly property bool panelVisible: root.panelState.visible

    function togglePanel(moduleName: string): string {
        return root.barAnchor.requestToggle() ? "ok" : `error: ${moduleName} module is hidden`;
    }

    function hidePanel(): void {
        root.panelState.visible = false;
    }

    // An outside dismissal: a toggle right after it does not reopen the panel.
    function closePanel(): string {
        root.panelState.closeFromOutside();
        return "ok";
    }
}
