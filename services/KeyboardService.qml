pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.services
import "KeyboardLogic.js" as KeyboardLogic

Singleton {
    id: root

    readonly property string rulesDir: "/usr/share/X11/xkb/rules"
    readonly property string session: Quickshell.env("HYPRLAND_INSTANCE_SIGNATURE") ?? ""

    property var current: KeyboardLogic.NONE
    property var picked: KeyboardLogic.NONE
    property var config: KeyboardLogic.NONE

    property string reconcileReason: "start"
    property int epoch: 0
    property int readEpoch: 0

    readonly property var catalog: KeyboardLogic.parseCatalog([idBaseRules.text(), idExtraRules.text()])
    readonly property var labels: root.catalog.map(entry => entry.label)
    readonly property bool ready: root.current.layout !== "" && root.reconcileReason === ""
    readonly property bool overridden: root.picked.layout !== ""
    readonly property string currentLabel: root.current.layout === "" ? "" : KeyboardLogic.labelFor(root.catalog, root.current)
    readonly property string configLabel: root.config.layout === "" ? "" : KeyboardLogic.labelFor(root.catalog, root.config)

    FileView {
        id: idBaseRules

        path: root.rulesDir + "/evdev.xml"
        printErrors: false
    }

    FileView {
        id: idExtraRules

        path: root.rulesDir + "/evdev.extras.xml"
        printErrors: false
    }

    StateFile {
        id: idKeyboardState

        name: "keyboard-layout"
        onParsed: text => root.applyState(text)
        onLoadedChanged: idReadRun.request()
    }

    Connections {
        target: Hyprland

        function onRawEvent(event): void {
            if (event.name !== "configreloaded")
                return;
            root.reconcileReason = idApplyRun.busy ? "start" : "reload";
            root.epoch += 1;
            idReadRun.request();
        }
    }

    QueuedProcess {
        id: idReadRun

        command: ["hyprctl", "-j", "--batch", "getoption input:kb_layout ; getoption input:kb_variant"]
        maxRetries: 5
        prepare: root.startRead
        onDone: root.applyRead(idReadRun.text)
    }

    QueuedProcess {
        id: idApplyRun

        prepare: choice => ["hyprctl", "eval", KeyboardLogic.applySpec(choice, HyprlandDispatch.escapeLua)]
        onDone: idReadRun.request()
    }

    IpcHandler {
        target: "keyboard"

        function set(layout: string): string {
            if (!root.ready)
                return "error: keyboard layout not read yet";
            const entry = KeyboardLogic.findBy(root.catalog, "key", layout);
            if (!entry)
                return "error: unknown layout";
            root.pick(entry);
            return "ok";
        }

        function reset(): string {
            if (!root.ready)
                return "error: keyboard layout not read yet";
            root.reset();
            return "ok";
        }

        function current(): string {
            return KeyboardLogic.keyOf(root.current);
        }
    }

    function startRead(): bool {
        if (!idKeyboardState.loaded || idApplyRun.busy)
            return false;
        root.readEpoch = root.epoch;
        return true;
    }

    function applyRead(text: string): void {
        if (root.readEpoch !== root.epoch)
            return;
        const value = KeyboardLogic.parseOptions(text);
        if (!value)
            return;
        root.current = value;
        if (root.reconcileReason === "")
            return;
        const next = KeyboardLogic.reconcile(root.reconcileReason, value, root.picked, root.config);
        root.reconcileReason = "";
        root.config = next.config;
        if (root.overridden)
            root.saveState();
        if (next.apply)
            root.apply(root.picked);
    }

    function apply(choice): void {
        root.epoch += 1;
        idApplyRun.request(choice);
    }

    function pick(entry): void {
        if (!root.ready)
            return;
        const choice = { layout: entry.layout, variant: entry.variant };
        if (KeyboardLogic.same(choice, root.config)) {
            root.reset();
            return;
        }
        root.picked = choice;
        root.saveState();
        root.apply(choice);
    }

    function pickLabel(label: string): void {
        const entry = KeyboardLogic.findBy(root.catalog, "label", label);
        if (entry)
            root.pick(entry);
    }

    function reset(): void {
        if (!root.ready || !root.overridden)
            return;
        root.picked = KeyboardLogic.NONE;
        root.saveState();
        if (root.config.layout !== "")
            root.apply(root.config);
    }

    function applyState(text: string): void {
        const parsed = KeyboardLogic.parseState(text);
        if (!parsed)
            return;
        root.picked = parsed.picked;
        if (parsed.config.layout !== "")
            root.config = parsed.config;
        if (!root.ready) {
            if (parsed.session !== "" && parsed.session !== root.session)
                root.reconcileReason = "reload";
            return;
        }
        const target = root.overridden ? root.picked : root.config;
        if (target.layout !== "")
            root.apply(target);
    }

    function saveState(): void {
        idKeyboardState.saveJson({ picked: root.picked, config: root.config, session: root.session });
    }
}
