.pragma library

// Font files whose family Qt does not know. `output` is one
// `<family>[,<alias>…]\t<path>` line per face, as FontService asks of fc-list.
// Qt appends ` [Foundry]` to a family that several foundries ship.
function missingFiles(output, families) {
    const known = new Set(families.map(family => family.replace(/ \[[^\]]*\]$/, "")));
    const files = new Set();
    for (const line of output.split("\n")) {
        const tab = line.indexOf("\t");
        if (tab > 0 && !line.slice(0, tab).split(",").some(name => known.has(name)))
            files.add(line.slice(tab + 1));
    }
    return [...files].sort();
}

function fileUrl(path) {
    return "file://" + path.split("/").map(encodeURIComponent).join("/");
}
