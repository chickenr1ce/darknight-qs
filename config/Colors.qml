pragma Singleton
import QtQuick
import qs.services

QtObject {
    id: root

    readonly property string mode: ThemeService.mode
    readonly property var palette: ThemeService.palette

    // Without a theme each token keeps the bundled default.
    readonly property color background: root.palette?.background ?? "#141118"
    readonly property color backgroundSecondary: root.palette?.dark_background ?? "#27222f"
    readonly property color surface: root.palette?.lighter_background ?? "#282936"

    readonly property color text: root.palette?.foreground ?? "#cac4d4"
    readonly property color textSecondary: (root.mode === "light" ? root.palette?.light_foreground : root.palette?.dark_foreground) ?? "#4f455f"
    readonly property color textSubtle: root.palette?.muted ?? "#9d93ad"

    readonly property color accent: root.palette?.accent ?? "#b4befe"
    readonly property color purple: root.palette?.magenta ?? "#a980db"
    readonly property color red: root.palette?.red ?? "#ff5252"
    readonly property color yellow: root.palette?.yellow ?? "#d7d370"
    readonly property color textFaint: root.contrastRatio(root.textSecondary, root.background) < root.contrastRatio(root.accent, root.background) ? root.textSecondary : root.mixInto(root.background, root.text, 0.2)

    readonly property color criticalCard: root.palette ? root.mixInto(root.background, root.red, 0.10) : "#2a161c"
    readonly property color criticalCardBorder: root.palette ? root.mixInto(root.background, root.red, 0.22) : "#40222b"

    readonly property color panel: background
    readonly property color panelBorder: surface
    readonly property color card: background
    readonly property color cardSecondary: backgroundSecondary
    readonly property color border: surface
    readonly property color accentDim: Qt.rgba(root.accent.r, root.accent.g, root.accent.b, 0.14)
    readonly property color selection: root.contrastRatio(root.accent, root.background) < 3 ? root.mixInto(root.background, root.text, 0.11) : root.accentDim
    readonly property color onAccent: background
    // Fixed dark ink for the always-pastel app letter tiles; theme-independent by design.
    readonly property color tileInk: Qt.rgba(0, 0, 0, 0.6)
    readonly property color danger: red
    readonly property color warning: yellow
    readonly property color accentSecondary: purple

    readonly property var themeSwatches: [root.accent, root.purple, root.text, root.surface, root.background]

    function relativeLuminance(value: color): real {
        const channel = c => c <= 0.03928 ? c / 12.92 : Math.pow((c + 0.055) / 1.055, 2.4);
        return 0.2126 * channel(value.r) + 0.7152 * channel(value.g) + 0.0722 * channel(value.b);
    }

    function contrastRatio(a: color, b: color): real {
        const la = root.relativeLuminance(a);
        const lb = root.relativeLuminance(b);
        return (Math.max(la, lb) + 0.05) / (Math.min(la, lb) + 0.05);
    }

    function mixInto(base: color, tint: color, amount: real): color {
        return Qt.rgba(
            base.r + (tint.r - base.r) * amount,
            base.g + (tint.g - base.g) * amount,
            base.b + (tint.b - base.b) * amount,
            1.0);
    }

    function appColor(appName: string): color {
        const key = (appName || "").trim().toLowerCase();
        if (key === "")
            return root.accent;
        let hash = 5381;
        for (let i = 0; i < key.length; i++)
            hash = (((hash * 33) + key.charCodeAt(i)) >>> 0);
        return Qt.hsla((((hash % 11) + 1) * 30) / 360, 0.65, 0.72, 1.0);
    }
}
