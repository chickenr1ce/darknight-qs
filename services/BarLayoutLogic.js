.pragma library

const SECTIONS = ["left", "right"];

function sameList(a, b) {
    return a.length === b.length && a.every((item, i) => item === b[i]);
}

function sameOrder(a, b) {
    return SECTIONS.every(section => sameList(a[section], b[section]));
}

function move(order, key, section, index) {
    if (!SECTIONS.includes(section) || !SECTIONS.some(name => order[name].includes(key)))
        return { left: order.left.slice(), right: order.right.slice() };
    const next = {};
    for (const name of SECTIONS)
        next[name] = order[name].filter(other => other !== key);
    next[section].splice(Math.max(0, Math.round(Number(index)) || 0), 0, key);
    return next;
}

// The width a key takes up, its trailing gap included; a hidden key takes none.
function advance(widths, visible, spacing, key) {
    return visible[key] === false ? 0 : (Number(widths[key]) || 0) + spacing;
}

function sectionStart(order, widths, visible, spacing, width, section) {
    if (section === "left")
        return 0;
    return width + spacing - order.right.reduce((sum, key) => sum + advance(widths, visible, spacing, key), 0);
}

function positions(order, widths, visible, spacing, width) {
    const x = {};
    const ends = {};
    for (const section of SECTIONS) {
        let cursor = sectionStart(order, widths, visible, spacing, width, section);
        for (const key of order[section]) {
            if (visible[key] !== false)
                x[key] = Math.round(cursor);
            cursor += advance(widths, visible, spacing, key);
        }
        ends[section] = cursor;
    }
    return {
        x: x,
        leftEnd: Math.round(ends.left),
        rightStart: Math.round(sectionStart(order, widths, visible, spacing, width, "right") - spacing)
    };
}

function dragX(pointerX, itemWidth, barWidth) {
    const span = Math.max(0, barWidth - itemWidth);
    return Math.max(0, Math.min(span, pointerX - itemWidth / 2)) || 0;
}

function shouldCancelRelease(pointerY, barHeight, topMargin) {
    return Number(pointerY) > Number(topMargin) + 2 * Number(barHeight);
}

// --- press lifecycle --------------------------------------------------------
//
// The bar slot holds a passive DragHandler behind its module (ADR 0021), so
// the press belongs to the module and the slot only sees grab transitions. A
// passive grab starts the hold; the hold arms the reorder; an ungrab ends the
// press. BarSlot maps PointerDevice.GrabTransition onto these event names
// (a .pragma library cannot read the Qt enum) and applies the effects this
// returns, which keeps the whole hold policy here instead of in a gate copy.

var PRESS = "press";
var HOLD = "hold";
var DRAG_START = "drag-start";
var DRAG_END = "drag-end";
var RELEASE = "release";
var ABANDON = "abandon";
var OTHER = "other";

var EFFECT_START_HOLD = "start-hold";
var EFFECT_STOP_HOLD = "stop-hold";
var EFFECT_BEGIN_DRAG = "begin-drag";
var EFFECT_END_DRAG = "end-drag";
var EFFECT_CANCEL_DRAG = "cancel-drag";
var EFFECT_DISMISS_TRAY = "dismiss-tray";

// pressTransition(state, event, context) -> { state, effects }
//
// context carries what the state cannot: handlerActive (the DragHandler holds
// an exclusive grab, so the drag ends on DRAG_END rather than at the release),
// ownsTrayMenu (this module owns the tray menu, so its press must not dismiss
// it) and trayMenuVisible (snapshotted at the press).
function pressTransition(state, event, context) {
    const ctx = context || {};
    const next = {
        pressed: state.pressed === true,
        armed: state.armed === true,
        trayMenuOpenAtPress: state.trayMenuOpenAtPress === true
    };
    const effects = [];
    const disarm = effect => {
        if (next.armed)
            effects.push(effect);
        next.armed = false;
    };

    if (event === PRESS && !next.pressed) {
        next.pressed = true;
        next.armed = false;
        next.trayMenuOpenAtPress = ctx.trayMenuVisible === true;
        effects.push(EFFECT_START_HOLD);
    } else if (event === HOLD && next.pressed && !next.armed) {
        next.armed = true;
        effects.push(EFFECT_BEGIN_DRAG);
    } else if (event === DRAG_START && !next.armed) {
        // The drag threshold was crossed before the hold elapsed: a twitchy
        // click, not a reorder, and the pending hold must not arm later.
        effects.push(EFFECT_STOP_HOLD);
    } else if (event === DRAG_END) {
        disarm(EFFECT_END_DRAG);
    } else if (event === ABANDON || event === RELEASE) {
        effects.push(EFFECT_STOP_HOLD);
        if (event === ABANDON)
            disarm(EFFECT_CANCEL_DRAG);
        else if (ctx.handlerActive !== true)
            disarm(EFFECT_END_DRAG);
        // The bar-wide dismiss area defers its tray-menu dismiss to this
        // release; the tray's own module keeps its menu.
        if (event === RELEASE && !next.armed && next.trayMenuOpenAtPress && ctx.ownsTrayMenu !== true)
            effects.push(EFFECT_DISMISS_TRAY);
        next.pressed = false;
        next.trayMenuOpenAtPress = false;
    }
    return { state: next, effects: effects };
}

// The slot under the pointer: one past every other key whose middle (a hidden
// key's position) lies left of it.
function dropTarget(order, widths, visible, spacing, width, draggedKey, pointerX) {
    const section = pointerX < width / 2 ? "left" : "right";
    let cursor = sectionStart(order, widths, visible, spacing, width, section);
    let index = 0;
    for (const key of order[section]) {
        const step = advance(widths, visible, spacing, key);
        if (key !== draggedKey && pointerX > cursor + (step === 0 ? 0 : (step - spacing) / 2))
            index += 1;
        cursor += step;
    }
    return { section: section, index: index };
}
