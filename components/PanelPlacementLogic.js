.pragma library

// Where a panel's window sits on its screen: centred under centerX, kept
// edgeMargin away from both sides. The window is wider than the panel by a
// junction curve on each side.
function placement({ screenWidth, panelWidth, centerX, junctionRadius, edgeMargin }) {
    const clampLeft = (raw, width) => Math.min(Math.max(raw, edgeMargin), Math.max(screenWidth - width - edgeMargin, edgeMargin));
    const width = Math.min(panelWidth, screenWidth - 2 * edgeMargin);
    const windowWidth = Math.trunc(width + 2 * junctionRadius);
    const left = clampLeft(centerX - width / 2, width);
    return { windowWidth: windowWidth, windowLeft: Math.round(clampLeft(left - junctionRadius, windowWidth)) };
}
