pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications
import qs.services
import "StateParsers.js" as StateParsers

PanelService {
    id: root

    property bool dndEnabled: false

    readonly property int maxVisibleToasts: 6

    readonly property ListModel notifications: ListModel {}

    readonly property ListModel toasts: ListModel {}

    readonly property int unreadCount: root.notifications.count

    readonly property var groups: {
        const byApp = new Map();
        for (let i = 0; i < root.notifications.count; i++) {
            const entry = root.notifications.get(i);
            if (!entry.notification)
                continue;
            const appName = entry.notification.appName;
            if (!byApp.has(appName))
                byApp.set(appName, []);
            byApp.get(appName).push({ notification: entry.notification, arrivedAt: entry.arrivedAt });
        }
        return Array.from(byApp, ([appName, notifications]) => ({ appName: appName, notifications: notifications }));
    }

    signal toastReceived(Notification notification)

    onDndEnabledChanged: root.saveNotificationSettings()

    onPanelVisibleChanged: {
        if (root.panelVisible)
            root.toasts.clear();
    }

    StateFile {
        id: idNotificationState

        name: "notifications"
        onParsed: text => root.applyNotificationSettings(text)
    }

    IpcHandler {
        target: "notifications"

        function toggle(): string {
            return root.togglePanel("notifications");
        }

        function close(): string {
            return root.closePanel();
        }
    }

    IpcHandler {
        target: "dnd"

        function toggle(): string {
            root.toggleDnd();
            return root.dndEnabled ? "on" : "off";
        }

        function on(): string {
            root.dndEnabled = true;
            return "on";
        }

        function off(): string {
            root.dndEnabled = false;
            return "off";
        }

        function status(): string {
            return root.dndEnabled ? "on" : "off";
        }
    }

    function toggleDnd() {
        root.dndEnabled = !root.dndEnabled;
    }

    function applyNotificationSettings(jsonText: string): void {
        root.dndEnabled = StateParsers.parseNotificationSettings(jsonText)?.dnd ?? root.dndEnabled;
    }

    function saveNotificationSettings(): void {
        idNotificationState.saveJson({ dnd: root.dndEnabled });
    }

    // Newest first, over a snapshot: each dismissal removes its own row.
    function dismissWhere(isWanted): void {
        const all = Array.from({ length: root.notifications.count }, (_, i) => root.notifications.get(i).notification);
        all.filter(notification => notification && isWanted(notification)).reverse().forEach(notification => notification.dismiss());
    }

    function dismissAll(): void {
        root.dismissWhere(() => true);
    }

    function dismissGroup(appName: string): void {
        root.dismissWhere(notification => notification.appName === appName);
    }

    function focusApp(notification: Notification) {
        if (!notification)
            return false;
        return HyprlandFocus.focusByTokens([notification.appName, notification.desktopEntry]);
    }

    function isCritical(notification) {
        return notification?.urgency === NotificationUrgency.Critical;
    }

    function invokeAction(notification, action) {
        if (!notification || !action)
            return;
        root.focusApp(notification);
        action.invoke();
    }

    function sendReply(notification, text) {
        const reply = text.trim();
        if (reply === "" || !notification)
            return false;
        const resident = notification.resident;
        notification.sendInlineReply(reply);
        if (resident)
            notification.dismiss();
        return true;
    }

    function announceToast(notification: Notification) {
        if (root.toasts.count >= root.maxVisibleToasts)
            root.toasts.remove(0);
        root.toasts.append({ toast: notification });
        root.toastReceived(notification);
    }

    function retireToast(notification: Notification): void {
        root.retireFrom(root.toasts, "toast", notification);
    }

    function retireFrom(model: ListModel, role: string, notification: Notification) {
        for (let i = model.count - 1; i >= 0; i--) {
            if (model.get(i)[role] === notification) {
                model.remove(i);
                return;
            }
        }
    }

    NotificationServer {
        actionsSupported: true
        bodySupported: true
        bodyMarkupSupported: true
        inlineReplySupported: true
        persistenceSupported: true
        keepOnReload: true

        onNotification: notification => {
            notification.tracked = true;
            root.notifications.append({ notification: notification, arrivedAt: Date.now() });

            if (!notification.lastGeneration && !root.dndEnabled && !root.panelVisible)
                root.announceToast(notification);

            notification.closed.connect(() => {
                root.retireToast(notification);
                root.retireFrom(root.notifications, "notification", notification);
            });
        }
    }
}
