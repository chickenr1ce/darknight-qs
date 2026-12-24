import QtQuick
import Quickshell
import qs.components
import qs.config
import qs.services

// A bar module: shown on the primary monitor while its BarVisibilityService key
// is on. With a `service` it also opens that service's panel from the bar.
ModuleBox {
    id: root

    required property string moduleKey
    property string monitorName: ""
    property ShellScreen triggerScreen: null
    // Owner of the barAnchor and panelState this module opens; null for none.
    property QtObject service: null
    property bool primaryOnly: true
    property bool available: true
    // Glyphs the module swaps between; the widest reserves the width.
    property list<string> reservedGlyphs: []

    readonly property bool onPrimary: Globals.onPrimaryMonitor(root.monitorName)
    readonly property bool shown: root.available && BarVisibilityService.isVisible(root.moduleKey) && (!root.primaryOnly || root.onPrimary)

    visible: root.shown
    minWidth: {
        if (root.reservedGlyphs.length === 0)
            return 0;
        // advanceWidth() is a call, so this read makes the binding follow the font.
        void idGlyphMetrics.height;
        return 2 * root.horizontalPadding + Math.max(...root.reservedGlyphs.map(glyph => idGlyphMetrics.advanceWidth(glyph)));
    }

    function togglePanel(): void {
        idPanelTrigger.toggle();
    }

    FontMetrics {
        id: idGlyphMetrics

        font.family: Globals.iconFontFamily
        font.pixelSize: Globals.fontPixelSize
    }

    PanelTrigger {
        id: idPanelTrigger

        anchor: root.service?.barAnchor ?? null
        panelState: root.service?.panelState ?? null
        trigger: root
        triggerScreen: root.triggerScreen
        active: root.visible && root.onPrimary
    }
}
