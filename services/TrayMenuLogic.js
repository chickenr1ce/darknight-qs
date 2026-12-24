.pragma library

// QsMenuButtonType: 0 none, 1 checkbox, 2 radio button.
const CHECK_KINDS = ["", "check", "radio"];
const STATE_CHECKED = 2;

function describeEntry(entry, children) {
    if (!entry)
        return null;
    if (entry.isSeparator)
        return { kind: "separator" };
    const text = entry.text ? String(entry.text) : "";
    if (text === "")
        return null;
    const submenu = entry.hasChildren ? tidy((children || []).map(child => describeEntry(child, []))) : [];
    return {
        kind: "item",
        id: text,
        text: text,
        hint: "",
        glyph: "",
        image: entry.icon ? String(entry.icon) : "",
        enabled: entry.enabled !== false,
        danger: false,
        check: CHECK_KINDS[entry.buttonType] ?? "",
        checked: entry.checkState === STATE_CHECKED,
        submenu: submenu,
        entry: entry
    };
}

// Drops skipped entries, and separators that lead, trail or repeat.
function tidy(list) {
    const items = list.filter(Boolean);
    return items.filter((item, i) => item.kind !== "separator"
        || (i > 0 && items[i - 1].kind !== "separator" && items.slice(i).some(next => next.kind !== "separator")));
}

function describe(entries, childLists) {
    return tidy((entries || []).map((entry, i) => describeEntry(entry, childLists ? childLists[i] : [])));
}
