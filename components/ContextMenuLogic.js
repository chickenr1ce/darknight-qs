.pragma library

function hasIndicator(list) {
    return list.some(item => item.check);
}

function hasSubmenu(item) {
    return (item?.submenu?.length ?? 0) > 0;
}

function isActionable(item) {
    return item?.kind === "item" && item.enabled !== false;
}

function actionableIndexes(list) {
    return Array.from(list.keys()).filter(index => isActionable(list[index]));
}
