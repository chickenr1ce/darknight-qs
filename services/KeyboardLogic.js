.pragma library

var NONE = { layout: "", variant: "" };

function decodeXml(text) {
    return text.replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, "\"")
        .replace(/&apos;/g, "'").replace(/&amp;/g, "&").trim();
}

function blocks(text, tag) {
    const pattern = new RegExp(`<${tag}>([\\s\\S]*?)</${tag}>`, "g");
    const out = [];
    let match;
    while ((match = pattern.exec(text)) !== null)
        out.push(match[1]);
    return out;
}

function configItem(block) {
    const name = /<name>([^<]*)<\/name>/.exec(block);
    const description = /<description>([^<]*)<\/description>/.exec(block);
    return name && description ? { name: decodeXml(name[1]), description: decodeXml(description[1]) } : null;
}

function keyOf(choice) {
    return choice.variant === "" ? choice.layout : `${choice.layout}(${choice.variant})`;
}

function same(a, b) {
    return a.layout === b.layout && a.variant === b.variant;
}

function parseCatalog(files) {
    const seen = {};
    const out = [];
    const add = (layout, variant, description) => {
        const key = keyOf({ layout: layout, variant: variant });
        if (seen[key])
            return;
        seen[key] = true;
        out.push({ layout: layout, variant: variant, key: key, description: description, label: `${description} · ${key}` });
    };
    for (const text of files) {
        for (const block of blocks(text, "layout")) {
            const split = block.indexOf("<variantList>");
            const layout = configItem(split === -1 ? block : block.slice(0, split));
            if (!layout || layout.name === "custom")
                continue;
            add(layout.name, "", layout.description);
            if (split === -1)
                continue;
            for (const variantBlock of blocks(block.slice(split), "variant")) {
                const variant = configItem(variantBlock);
                if (variant)
                    add(layout.name, variant.name, variant.description);
            }
        }
    }
    return out.sort((a, b) => a.description.localeCompare(b.description) || (a.key < b.key ? -1 : 1));
}

function findBy(catalog, field, value) {
    return catalog.find(entry => entry[field] === value) ?? null;
}

function labelFor(catalog, choice) {
    const key = keyOf(choice);
    return findBy(catalog, "key", key)?.label ?? key;
}

function optionText(value) {
    return value === "[[EMPTY]]" ? "" : value;
}

function parseOptions(text) {
    const values = {};
    for (const block of text.match(/\{[^{}]*\}/g) ?? []) {
        try {
            const option = JSON.parse(block);
            values[option.option] = option.str;
        } catch (e) {
            return null;
        }
    }
    const layout = values["input:kb_layout"];
    const variant = values["input:kb_variant"];
    if (typeof layout !== "string" || typeof variant !== "string")
        return null;
    return { layout: optionText(layout) || "us", variant: optionText(variant) };
}

function applySpec(choice, escape) {
    return `hl.config({ input = { kb_layout = "${escape(choice.layout)}", kb_variant = "${escape(choice.variant)}" } })`;
}

function choiceFrom(value) {
    if (!value || typeof value.layout !== "string" || typeof value.variant !== "string" || value.layout === "")
        return NONE;
    return { layout: value.layout, variant: value.variant };
}

function parseState(text) {
    let parsed = null;
    try {
        parsed = JSON.parse(text);
    } catch (e) {
        return null;
    }
    if (parsed === null || typeof parsed !== "object")
        return null;
    return { picked: choiceFrom(parsed.picked), config: choiceFrom(parsed.config), session: typeof parsed.session === "string" ? parsed.session : "" };
}

function reconcile(reason, current, picked, config) {
    if (picked.layout === "")
        return { config: current, apply: false };
    const applied = same(current, picked);
    if (reason === "start" && applied)
        return { config: config, apply: false };
    return { config: current, apply: !applied };
}
