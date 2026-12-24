.pragma library

function filtering(filter) {
    return filter !== "";
}

function matches(filter, label) {
    return label.toLowerCase().includes(filter.toLowerCase());
}

function sectionMatches(query, title, options) {
    return [title, ...(options || [])].some(label => matches(query, label));
}
