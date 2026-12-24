import QtQuick
import qs.components
import qs.config
import "ContextMenuLogic.js" as ContextMenuLogic

// Generic in-card context menu. The caller supplies a descriptor list and a
// header and positions the menu with openAt(): it opens at the anchor and
// shifts to stay inside the host's width and boundsHeight. Descriptors:
//   { kind: "item"|"separator"|"label", id, text, hint, danger, enabled,
//     image, glyph, actionIndex, check, checked, submenu: [ ...same shape... ] }
// "image" is a resolved icon source, "glyph" a font glyph, "check" is "check"
// or "radio" and "checked" its state. One submenu level is rendered to the
// side, shifted up and flipped left to stay in bounds.
Item {
    id: root

    property bool opened: false
    property var items: []
    property var header: null
    property point anchor: Qt.point(0, 0)

    // The keyboard and hover position: level 0 is the menu, 1 the submenu.
    property int activeLevel: 0
    property int activeIndex: -1
    property int submenuFor: -1
    property real submenuAnchorY: 0

    // A host shorter than its menu sets windowRoom, the height of its window,
    // to let the menu hang below the card down to the window's bottom edge. The
    // host then adds inputBox to its input mask. slideOffset is the panel's
    // slide, so a menu opened mid-slide measures against the settled position.
    property real windowRoom: 0
    property real slideOffset: 0
    property real settledY: 0
    readonly property real boundsHeight: Math.max(root.height, root.windowRoom - root.settledY)

    readonly property var submenuItems: root.items[root.submenuFor]?.submenu ?? []
    readonly property bool shown: idMenu.visible
    // Bounding box of the open menu and submenu, empty when closed.
    readonly property Item inputBox: idInputBox

    signal closed()
    signal triggered(item: var)
    signal typedText(text: string)

    focus: root.opened

    Keys.onPressed: event => root.handleKey(event)
    // Without this the panel's own Escape shortcut would win.
    Keys.onShortcutOverride: event => {
        if (root.opened && event.key === Qt.Key_Escape)
            event.accepted = true;
    }

    MouseArea {
        anchors.fill: parent

        visible: root.opened
        hoverEnabled: true
        acceptedButtons: Qt.AllButtons
        onPressed: root.closeMenu()
    }

    // Also catches clicks in its own empty corners, beside a submenu that hangs
    // past the host, so they close the menu instead of being swallowed.
    MouseArea {
        id: idInputBox

        readonly property bool wide: idSubmenu.visible

        x: idInputBox.wide ? Math.min(idMenu.x, idSubmenu.x) : idMenu.x
        y: idInputBox.wide ? Math.min(idMenu.y, idSubmenu.y) : idMenu.y
        width: !root.opened ? 0 : Math.max(idMenu.x + idMenu.width,
            idInputBox.wide ? idSubmenu.x + idSubmenu.width : 0) - idInputBox.x
        height: !root.opened ? 0 : Math.max(idMenu.y + idMenu.height,
            idInputBox.wide ? idSubmenu.y + idSubmenu.height : 0) - idInputBox.y
        acceptedButtons: Qt.AllButtons
        onPressed: root.closeMenu()
    }

    MenuColumn {
        id: idMenu

        x: root.fit(root.anchor.x, idMenu.width, root.width)
        y: root.fit(root.anchor.y, idMenu.height, root.boundsHeight)
        visible: root.opened || idMenu.opacity > 0
        opacity: root.opened ? 1 : 0
        maxHeight: root.boundsHeight - 2 * Globals.menuMargin
        entries: root.items
        header: root.header
        activeIndex: root.activeLevel === 0 ? root.activeIndex : -1
        onHovered: index => root.select(0, index)
        onPicked: index => root.activate(0, index)
    }

    MenuColumn {
        id: idSubmenu

        readonly property real rightX: idMenu.x + idMenu.width + Globals.menuSubmenuGap

        x: idSubmenu.rightX + idSubmenu.width + Globals.menuMargin <= root.width ? idSubmenu.rightX
            : Math.max(Globals.menuMargin, idMenu.x - idSubmenu.width - Globals.menuSubmenuGap)
        y: root.fit(root.submenuAnchorY, idSubmenu.height, root.boundsHeight)
        visible: root.opened && root.submenuItems.length > 0
        opacity: idSubmenu.visible ? 1 : 0
        maxHeight: idMenu.maxHeight
        entries: root.submenuItems
        activeIndex: root.activeLevel === 1 ? root.activeIndex : -1
        onHovered: index => root.select(1, index)
        onPicked: index => root.activate(1, index)
    }

    // The position nearest to `wanted` that keeps `size` inside `bounds`.
    function fit(wanted: real, size: real, bounds: real): real {
        return Math.max(Globals.menuMargin, Math.min(wanted, bounds - size - Globals.menuMargin));
    }

    function openAt(x: real, y: real): void {
        root.anchor = Qt.point(x, y);
        root.settledY = root.mapToItem(null, 0, 0).y - root.slideOffset;
        root.select(0, -1);
        root.opened = true;
        root.forceActiveFocus();
        Qt.callLater(() => {
            if (root.opened)
                root.forceActiveFocus();
        });
    }

    function closeMenu(): void {
        if (!root.opened)
            return;
        root.opened = false;
        root.select(0, -1);
        root.closed();
    }

    function select(level: int, index: int): void {
        root.activeLevel = level;
        root.activeIndex = index;
        if (level === 1)
            return;
        root.submenuFor = ContextMenuLogic.hasSubmenu(root.items[index]) ? index : -1;
        if (root.submenuFor >= 0)
            root.submenuAnchorY = idMenu.rowAt(index).mapToItem(root, 0, 0).y;
    }

    // Selects the entry at `position(order, current)` among the enabled ones.
    function step(position: var): void {
        const level = root.activeLevel;
        const order = ContextMenuLogic.actionableIndexes(level === 1 ? root.submenuItems : root.items);
        if (order.length === 0)
            return;
        const index = order[position(order.length, order.indexOf(root.activeIndex))];
        root.select(level, index);
        (level === 1 ? idSubmenu : idMenu).reveal(index);
    }

    function enterSubmenu(): void {
        if (root.activeLevel === 1 || root.submenuFor < 0)
            return;
        root.select(1, -1);
        root.step(() => 0);
    }

    function activate(level: int, index: int): void {
        const item = (level === 1 ? root.submenuItems : root.items)[index];
        if (!ContextMenuLogic.isActionable(item))
            return;
        if (ContextMenuLogic.hasSubmenu(item)) {
            root.select(level, index);
            root.enterSubmenu();
            return;
        }
        root.closeMenu();
        root.triggered(item);
    }

    function handleKey(event: var): void {
        if (!root.opened)
            return;
        switch (event.key) {
        case Qt.Key_Down:
            root.step((count, current) => (current + 1) % count);
            break;
        case Qt.Key_Up:
            root.step((count, current) => current <= 0 ? count - 1 : current - 1);
            break;
        case Qt.Key_Home:
            root.step(() => 0);
            break;
        case Qt.Key_End:
            root.step(count => count - 1);
            break;
        case Qt.Key_Right:
            root.enterSubmenu();
            break;
        case Qt.Key_Left:
        case Qt.Key_Escape:
            if (root.activeLevel === 1)
                root.select(0, root.submenuFor);
            else
                root.closeMenu();
            break;
        case Qt.Key_Return:
        case Qt.Key_Enter:
            root.activate(root.activeLevel, root.activeIndex);
            break;
        default:
            if (event.text < " " || (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)))
                return;
            root.closeMenu();
            root.typedText(event.text);
        }
        event.accepted = true;
    }
}
