.pragma library

// Left to right, then top to bottom, then by name, so "first" is stable.
function byPosition(screens) {
    return Array.from(screens).sort((a, b) => a.x - b.x || a.y - b.y
        || (a.name < b.name ? -1 : (a.name > b.name ? 1 : 0)));
}

// The override while its screen is connected, else the first screen.
function primaryName(ordered, override) {
    return ordered.some(screen => screen.name === override) ? override : ordered[0]?.name ?? "";
}

function isPrimary(monitorName, primary) {
    return monitorName === "" || monitorName === primary;
}
