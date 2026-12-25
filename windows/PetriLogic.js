.pragma library

// Conway's Game of Life on a grid that wraps at its edges. A cell is ALIVE, or
// counts down to 0 after it dies, which is the trail the view fades out.
const ALIVE = 4;
const SEED_DENSITY = 0.25;
const PATCH_RADIUS = 2;
const PATCH_DENSITY = 0.5;
const IDLE_FEED_CHANCE = 0.03;
const BUSY_FEED_CHANCE = 0.5;

// A `.pragma library` const is private to the file, so the view asks for it.
function aliveLevel() {
    return ALIVE;
}

function seed(columns, rows, random) {
    const cells = [];
    for (let i = 0; i < columns * rows; i++)
        cells.push(random() < SEED_DENSITY ? ALIVE : 0);
    return cells;
}

function step(cells, columns, rows) {
    const next = new Array(cells.length);
    for (let row = 0; row < rows; row++) {
        const above = (row + rows - 1) % rows * columns;
        const here = row * columns;
        const below = (row + 1) % rows * columns;
        for (let column = 0; column < columns; column++) {
            const left = (column + columns - 1) % columns;
            const right = (column + 1) % columns;
            const neighbours = [
                above + left, above + column, above + right,
                here + left, here + right,
                below + left, below + column, below + right
            ];
            let count = 0;
            for (let i = 0; i < 8; i++) {
                if (cells[neighbours[i]] === ALIVE)
                    count++;
            }
            const cell = cells[here + column];
            const lives = count === 3 || (count === 2 && cell === ALIVE);
            next[here + column] = lives ? ALIVE : Math.max(0, cell - 1);
        }
    }
    return next;
}

// A new grid with a random clump of live cells around one cell.
function dropPatch(cells, columns, rows, column, row, random) {
    const next = cells.slice();
    for (let dy = -PATCH_RADIUS; dy <= PATCH_RADIUS; dy++) {
        for (let dx = -PATCH_RADIUS; dx <= PATCH_RADIUS; dx++) {
            if (random() < PATCH_DENSITY)
                next[(row + dy + rows) % rows * columns + (column + dx + columns) % columns] = ALIVE;
        }
    }
    return next;
}

// The chance that one step drops a patch, from idle to a fully busy CPU.
function feedChance(cpuPercent) {
    const load = Math.max(0, Math.min(100, Number(cpuPercent) || 0)) / 100;
    return IDLE_FEED_CHANCE + (BUSY_FEED_CHANCE - IDLE_FEED_CHANCE) * load;
}
