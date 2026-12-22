.pragma library

function rank(text, needle) {
    if (text.endsWith(" " + needle))
        return 0;
    if (text.startsWith(needle))
        return 1;
    if (text.indexOf(needle) === -1)
        return -1;
    return text.split(/[\s().,·/-]+/).some(word => word.startsWith(needle)) ? 2 : 3;
}

function filter(options, query, limit) {
    const needle = query.trim().toLowerCase();
    if (needle === "")
        return options.slice(0, limit);
    const buckets = [[], [], [], []];
    for (const option of options) {
        const score = rank(option.toLowerCase(), needle);
        if (score !== -1)
            buckets[score].push(option);
    }
    return [].concat(...buckets).slice(0, limit);
}
