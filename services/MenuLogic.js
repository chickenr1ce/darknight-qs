.pragma library

// The ContextMenu model item, with every role the menu reads.
function item(kind, extra) {
    return Object.assign({
        kind: kind,
        id: "",
        text: "",
        hint: "",
        danger: false,
        enabled: true,
        image: "",
        actionIndex: -1,
        workspace: -1,
        submenu: []
    }, extra);
}

function radioItem(id, text, checked) {
    return item("item", { id: id, text: text, check: "radio", checked: checked });
}

function separator() {
    return item("separator");
}

function label(text) {
    return item("label", { text: text });
}
