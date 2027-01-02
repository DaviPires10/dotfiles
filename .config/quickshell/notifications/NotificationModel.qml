import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Notifications

pragma ComponentBehavior: Bound

Scope {
    id: root

    property var notifications: []
    property var history: []
    readonly property var notificationGroups: root.groupEntries(root.notifications)
    readonly property var historyGroups: root.groupEntries(root.history)
    // Notifications that are still open and carry actions, by item key. Kept
    // out of history because history is saved as JSON.
    property var actionable: ({})
    property bool historyVisible: false
    signal escapeRequested
    property int sequence: 0
    readonly property string sessionKey: Date.now().toString(36) + "-" + Math.random().toString(36).slice(2)
    property bool doNotDisturb: false
    property int popupTimeoutMs: 6000
    property string policyState: "loading"
    readonly property bool initialLoading: policyState === "loading" || policyState === "defaults" || policySaving
    property string policyDetail: "Loading notification policy"
    property bool policySaving: false
    property bool policyReloadPending: false
    property bool confirmedDoNotDisturb: false
    property int confirmedPopupTimeoutMs: 6000

    readonly property int criticalTimeoutMs: 10000
    readonly property int batteryConnectedTimeoutMs: 3000
    property int dismissedBatterySeverity: 0
    readonly property int maxVisible: 4
    readonly property int maxHistory: 50
    readonly property var popupTimeoutOptions: [4000, 6000, 10000]
    readonly property bool popupSuppressed: root.policyState === "loading"
        || root.policyState === "partial"
        || root.policyState === "unavailable"
        || root.policySaving || root.doNotDisturb
    readonly property bool policyMutationReady: !root.policySaving
        && (root.policyState === "available" || root.policyState === "defaults")
    readonly property bool policyResetReady: !root.policySaving
        && root.policyState !== "loading"
    readonly property string homeDir: Quickshell.env("HOME") || ""
    readonly property string configuredConfigHome: Quickshell.env("XDG_CONFIG_HOME") || ""
    readonly property string configHome: root.configuredConfigHome.startsWith("/")
        ? root.configuredConfigHome : root.homeDir + "/.config"
    readonly property string configDir: root.configHome + "/quickshell"
    readonly property string policyPath: root.configDir + "/notification-settings.json"
    readonly property string cacheDir: (Quickshell.env("XDG_CACHE_HOME") || (Quickshell.env("HOME") + "/.cache")) + "/quickshell"
    readonly property string historyPath: cacheDir + "/notification-history.json"

    Component.onCompleted: Quickshell.execDetached(["mkdir", "-p", configDir, cacheDir])

    function validPopupTimeout(value) {
        return root.popupTimeoutOptions.indexOf(value) >= 0;
    }

    function usePolicyDefaults() {
        root.doNotDisturb = false;
        root.popupTimeoutMs = 6000;
    }

    function dismissNonCriticalPopups() {
        const current = root.notifications.slice();
        for (const item of current) {
            if (item.urgencyName !== "critical") root.closeItem(item, false);
        }
    }

    function applyDoNotDisturb(enabled) {
        root.doNotDisturb = enabled;
        if (enabled) root.dismissNonCriticalPopups();
    }

    function beginPolicyReload(dismissExisting) {
        root.policyState = "loading";
        root.policyDetail = "Reloading notification policy";
        if (dismissExisting !== false) root.dismissNonCriticalPopups();
        policyFile.reload();
    }

    function loadPolicy() {
        let policy = null;
        try {
            policy = JSON.parse(policyFile.text());
        } catch (error) {
            root.usePolicyDefaults();
            root.dismissNonCriticalPopups();
            root.policyState = "partial";
            root.policyDetail = "Saved notification policy could not be parsed; safe defaults are active until reset";
            return;
        }
        if (policy === null || typeof policy !== "object" || Array.isArray(policy)
                || policy.version !== 1 || typeof policy.doNotDisturb !== "boolean"
                || !root.validPopupTimeout(policy.popupTimeoutMs)) {
            root.usePolicyDefaults();
            root.dismissNonCriticalPopups();
            root.policyState = "partial";
            root.policyDetail = "Saved notification policy is invalid; safe defaults are active until reset";
            return;
        }
        root.applyDoNotDisturb(policy.doNotDisturb);
        root.popupTimeoutMs = policy.popupTimeoutMs;
        if (root.policySaving) return;
        root.confirmedDoNotDisturb = root.doNotDisturb;
        root.confirmedPopupTimeoutMs = root.popupTimeoutMs;
        root.policyState = "available";
        root.policyDetail = "Managed notification policy is active";
    }

    function savePolicy() {
        root.policySaving = true;
        root.policyState = "saving";
        root.policyDetail = "Saving notification policy";
        policyFile.setText(JSON.stringify({
            "version": 1,
            "doNotDisturb": root.doNotDisturb,
            "popupTimeoutMs": root.popupTimeoutMs
        }) + "\n");
    }

    function setDoNotDisturb(enabled) {
        if (!root.policyMutationReady || root.doNotDisturb === enabled) return;
        root.applyDoNotDisturb(enabled);
        root.savePolicy();
    }

    function setPopupTimeout(value) {
        if (!root.policyMutationReady || !root.validPopupTimeout(value)
                || root.popupTimeoutMs === value) return;
        root.popupTimeoutMs = value;
        root.savePolicy();
    }

    function resetPolicy() {
        if (!root.policyResetReady) return;
        if ((root.policyState === "available" || root.policyState === "defaults")
                && !root.doNotDisturb
                && root.popupTimeoutMs === 6000) return;
        root.usePolicyDefaults();
        root.savePolicy();
    }

    function policyStatus() {
        return "notification-policy\t1\t" + Quickshell.processId + "\t"
            + (root.policyMutationReady ? "available" : "unavailable");
    }

    function urgencyName(urgency) {
        if (urgency === NotificationUrgency.Critical) {
            return "critical";
        }
        if (urgency === NotificationUrgency.Low) {
            return "low";
        }
        return "normal";
    }

    // Group entries by app while preserving newest-first order inside each
    // group and first-seen order between groups.
    function groupEntries(entries) {
        const list = entries || [];
        const groups = [];
        const index = {};
        for (let i = 0; i < list.length; i++) {
            const item = list[i];
            const appName = item.appName || "Notification";
            const key = appName.toLowerCase();
            if (!(key in index)) {
                index[key] = groups.length;
                groups.push({
                    "key": key,
                    "appName": appName,
                    "count": 0,
                    "items": []
                });
            }
            const group = groups[index[key]];
            group.items.push(item);
            group.count = group.items.length;
        }
        return groups;
    }

    function inferredIconName(appName, desktopEntry) {
        const key = ((appName || "") + " " + (desktopEntry || "")).toLowerCase();
        if (key.includes("whatsapp") || key.includes("zapfast")) return "whatsapp";
        if (key.includes("discord")) return "discord";
        if (key.includes("telegram")) return "telegram";
        if (key.includes("spotify")) return "spotify-client";
        if (key.includes("firefox")) return "firefox";
        if (desktopEntry && Quickshell.hasThemeIcon(desktopEntry)) return desktopEntry;
        return "";
    }

    function resolveAppIcon(notification) {
        let icon = String(notification.appIcon || "").trim();
        if (!icon) icon = root.inferredIconName(notification.appName, notification.desktopEntry);
        if (!icon) return "";
        if (icon.startsWith("/") || icon.includes("://"))
            return icon;
        return Quickshell.iconPath(icon);
    }

    function isMediaNotification(notification) {
        if (!notification) return false;
        const hints = notification.hints || {};
        if (hints["x-quickshell-media-player"] !== undefined) return true;
        return String(notification.appName || "") === "Now Playing";
    }

    function batteryState(notification) {
        if (!notification) return "";
        const hints = notification.hints || {};
        const raw = hints["x-quickshell-battery-state"];
        if (raw === undefined || raw === null) return "";
        const value = String(raw).toLowerCase();
        if (value === "low" || value === "critical"
                || value === "charging" || value === "full") return value;
        return "";
    }

    function batteryLevel(notification) {
        if (!notification) return -1;
        const hints = notification.hints || {};
        const raw = hints["x-quickshell-battery-level"];
        if (raw === undefined || raw === null) return -1;
        const value = Number(raw);
        if (!Number.isFinite(value)) return -1;
        return Math.max(0, Math.min(100, Math.round(value)));
    }

    function batteryAlertRank(state) {
        if (state === "critical") return 2;
        if (state === "low") return 1;
        return 0;
    }

    function isBatteryConnectedState(state) {
        return state === "charging" || state === "full";
    }

    function shouldSkipHistory(notification) {
        if (!notification) return false;
        if (notification.transient === true) return true;
        const hints = notification.hints || {};
        if (hints["x-quickshell-skip-history"] !== undefined) return true;
        if (root.isMediaNotification(notification)) return true;
        if (root.batteryState(notification)) return true;
        return String(notification.appName || "") === "Wallpaper";
    }

    function snapshot(notification, key, previousBatteryLevel) {
        const actions = (notification.actions || []).map(action => ({
            "identifier": action.identifier,
            "text": action.text
        }));
        const critical = notification.urgency === NotificationUrgency.Critical;
        const state = root.batteryState(notification);
        const level = root.batteryLevel(notification);
        const previousLevel = previousBatteryLevel !== undefined
            && previousBatteryLevel !== null && previousBatteryLevel >= 0
            ? previousBatteryLevel : 0;
        let timeoutMs = critical && actions.length > 0 ? 0
            : critical ? root.criticalTimeoutMs : root.popupTimeoutMs;
        if (state === "low" || state === "critical") {
            timeoutMs = 0;
        } else if (root.isBatteryConnectedState(state)) {
            timeoutMs = root.batteryConnectedTimeoutMs;
        }
        return {
            "key": key,
            "notification": notification,
            "appName": notification.appName || "Notification",
            "summary": notification.summary || "",
            "body": notification.body || "",
            "image": String(notification.image || ""),
            "appIcon": root.resolveAppIcon(notification),
            "urgency": notification.urgency,
            "urgencyName": root.urgencyName(notification.urgency),
            "actions": actions,
            "hasDefaultAction": actions.some(action => action.identifier === "default"),
            "hasInlineReply": notification.hasInlineReply === true,
            "inlineReplyPlaceholder": notification.inlineReplyPlaceholder || "Reply...",
            "batteryState": state,
            "batteryLevel": level,
            "batteryFromLevel": level >= 0 ? previousLevel : -1,
            "skipHistory": root.shouldSkipHistory(notification),
            // A critical notification that asks for a decision stays up until
            // the user answers or dismisses it.
            "timeoutMs": timeoutMs
        };

    }

    function add(notification) {
        if (!notification) return;
        const initialState = root.batteryState(notification);
        if (root.isBatteryConnectedState(initialState)) {
            // A connected notice only updates an alert that is still on
            // screen. A fresh notification means that alert is already gone.
            root.dismissedBatterySeverity = 0;
            return;
        }
        const initialRank = root.batteryAlertRank(initialState);
        if (initialRank > 0 && initialRank <= root.dismissedBatterySeverity) {
            // Do not pop the alert back up for declining updates after the
            // user dismissed the same or a more severe warning.
            return;
        }
        notification.tracked = true;
        root.sequence += 1;
        const key = root.sessionKey + "-" + notification.id + "-" + root.sequence;
        const item = root.snapshot(notification, key, -1);
        let latest = item;
        let closed = false;
        let watchedActions = [];
        function refresh() {
            if (closed) return;
            // Action objects can be reused when only their label changes.
            const currentActions = notification.actions || [];
            for (const action of watchedActions) {
                if (action && action.textChanged && currentActions.indexOf(action) < 0)
                    action.textChanged.disconnect(scheduleRefresh);
            }
            for (const action of currentActions) {
                if (watchedActions.indexOf(action) < 0) action.textChanged.connect(scheduleRefresh);
            }
            watchedActions = currentActions.slice();
            const previous = root.notifications.find(n => n.key === key);
            const updated = root.snapshot(notification, key,
                previous && previous.batteryLevel >= 0 ? previous.batteryLevel : -1);
            latest = updated;
            if (root.isBatteryConnectedState(updated.batteryState))
                root.dismissedBatterySeverity = 0;
            const visible = root.notifications.some(n => n.key === key);
            root.notifications = root.notifications.map(n => n.key === key ? updated : n);
            if (updated.actions.length > 0 || updated.hasInlineReply)
                root.rememberActionable(key, notification);
            else root.forgetActionable(key);
            root.addHistory(updated);
            if ((root.popupSuppressed && updated.urgencyName !== "critical")
                    || (!visible && !root.keepsOpen(updated))) notification.expire();
        };
        // Quickshell may emit label signals while it is still replacing the
        // list. Refresh once after the whole update, not from partial state.
        function scheduleRefresh() { Qt.callLater(refresh); }
        notification.actionsChanged.connect(scheduleRefresh);
        notification.urgencyChanged.connect(scheduleRefresh);
        notification.appNameChanged.connect(scheduleRefresh);
        notification.summaryChanged.connect(scheduleRefresh);
        notification.bodyChanged.connect(scheduleRefresh);
        notification.imageChanged.connect(scheduleRefresh);
        notification.appIconChanged.connect(scheduleRefresh);
        notification.desktopEntryChanged.connect(scheduleRefresh);
        notification.hasInlineReplyChanged.connect(scheduleRefresh);
        notification.inlineReplyPlaceholderChanged.connect(scheduleRefresh);
        notification.hintsChanged.connect(scheduleRefresh);
        watchedActions = (notification.actions || []).slice();
        for (const action of watchedActions) action.textChanged.connect(scheduleRefresh);

        notification.closed.connect(reason => {
            closed = true;
            if (reason === NotificationCloseReason.Dismissed) {
                const rank = root.batteryAlertRank(latest.batteryState);
                if (rank > root.dismissedBatterySeverity)
                    root.dismissedBatterySeverity = rank;
            }
            root.remove(item.key);
            root.forgetActionable(item.key);
        });
        if (item.actions.length > 0 || item.hasInlineReply)
            root.rememberActionable(item.key, notification);
        root.addHistory(item);

        if (root.popupSuppressed && item.urgencyName !== "critical") {
            notification.expire();
            return;
        }

        const existing = root.notifications.filter(n => n.notification && n.notification.id !== notification.id);
        const candidates = [item].concat(existing);
        const overflow = candidates.slice(root.maxVisible);
        root.notifications = candidates.slice(0, root.maxVisible);

        for (const overflowItem of overflow) {
            root.closeItem(overflowItem, root.keepsOpen(overflowItem));
        }
    }

    // A critical notification that asks for a decision stays open until it is
    // answered or dismissed, even when its popup is pushed off screen.
    function keepsOpen(item) {
        return item.urgencyName === "critical" && (item.actions || []).length > 0;
    }

    function rememberActionable(key, notification) {
        const next = Object.assign({}, root.actionable);
        next[key] = notification;
        root.actionable = next;
    }

    function forgetActionable(key) {
        if (!(key in root.actionable)) return;
        const next = Object.assign({}, root.actionable);
        delete next[key];
        root.actionable = next;
    }

    function actionsFor(key) {
        const notification = root.actionable[key];
        if (!notification) return [];
        return (notification.actions || []).map(action => ({
            "identifier": action.identifier,
            "text": action.text
        }));
    }

    function canReply(key) {
        const notification = root.actionable[key];
        return !!notification && notification.hasInlineReply === true;
    }

    function replyPlaceholder(key) {
        const notification = root.actionable[key];
        return notification && notification.inlineReplyPlaceholder
            ? String(notification.inlineReplyPlaceholder) : "Reply...";
    }

    function sendInlineReply(key, text) {
        const notification = root.actionable[key];
        const value = String(text || "").trim();
        if (!notification || notification.hasInlineReply !== true
                || value.length === 0) return false;
        notification.sendInlineReply(value);
        return true;
    }

    function invokeAction(key, identifier) {
        const notification = root.actionable[key];
        if (!notification) return false;
        const action = (notification.actions || []).find(candidate => candidate.identifier === identifier);
        if (!action) return false;
        // A click queued before the coalesced refresh must not run a newly
        // relabeled action under an old popup label.
        const popup = root.notifications.find(item => item.key === key);
        const shown = popup ? popup.actions.find(candidate => candidate.identifier === identifier) : null;
        if (popup && (!shown || shown.text !== action.text)) return false;
        root.remove(key);
        // Quickshell reports ActionInvoked and closes a non-resident
        // notification, which forgets it through the closed handler.
        action.invoke();
        return true;
    }

    function remove(key) {
        root.notifications = root.notifications.filter(n => n.key !== key);
    }

    function clear() {
        const current = root.notifications.slice();
        root.notifications = [];

        for (const item of current) {
            root.closeItem(item, false);
        }
    }

    function addHistory(item) {
        if (item.skipHistory) return;
        const entry = {
            "key": item.key,
            "appName": item.appName,
            "summary": item.summary,
            "body": item.body,
            "image": item.image || "",
            "appIcon": item.appIcon || "",
            "urgency": item.urgency,
            "urgencyName": item.urgencyName,
            "timestamp": Date.now()
        };

        const kept = [entry].concat(root.history.filter(previous => previous.key !== item.key));
        root.history = kept.slice(0, root.maxHistory);
        // An actionable notification pushed out of the history and not on
        // screen can no longer be answered, so close it instead of keeping it.
        for (const evicted of kept.slice(root.maxHistory)) {
            if (root.notifications.some(n => n.key === evicted.key)) continue;
            const notification = root.actionable[evicted.key];
            if (notification) notification.dismiss();
        }
        root.saveHistory();
    }

    function removeHistory(key) {
        if (!root.history.some(entry => entry.key === key)) return;
        root.history = root.history.filter(entry => entry.key !== key);
        root.saveHistory();
        const notification = root.actionable[key];
        if (notification) {
            notification.dismiss();
            root.forgetActionable(key);
        }
        root.remove(key);
    }

    function clearHistory() {
        for (const key of Object.keys(root.actionable)) {
            const notification = root.actionable[key];
            if (notification) notification.dismiss();
        }
        root.actionable = {};
        root.history = [];
        root.saveHistory();
    }

    function closeHistory() {
        root.historyVisible = false;
    }

    function openHistory() {
        root.historyVisible = true;
    }

    function goBack() {
        if (root.historyVisible)
            root.escapeRequested();
    }

    function toggleHistory() {
        root.historyVisible = !root.historyVisible;
    }

    function historyLatestSummary() {
        return root.history.length > 0 ? root.history[0].summary : "";
    }

    function stableImageSource(source) {
        const value = String(source || "");
        // Pixmap handles from image-data only live as long as the notification.
        return value.startsWith("image://qsimage/") ? "" : value;
    }

    function loadHistory() {
        root.history = (historyFile.notifications || []).slice(0, root.maxHistory)
            .map(entry => Object.assign({}, entry, {
                "image": root.stableImageSource(entry.image)
            }));
    }

    function saveHistory() {
        historyFile.notifications = root.history.map(entry => Object.assign({}, entry, {
            "image": root.stableImageSource(entry.image)
        }));
        historyFile.writeAdapter();
    }

    function closeItem(item, expired) {
        if (!item) {
            return;
        }

        root.remove(item.key);
        if (!item.notification) {
            return;
        }

        // Leaves the popup list but stays open, so its actions remain
        // available from the history.
        if (expired && root.keepsOpen(item)) {
            if (!root.history.some(entry => entry.key === item.key)) item.notification.dismiss();
            return;
        }

        if (expired) {
            item.notification.expire();
        } else {
            item.notification.dismiss();
        }
    }

    function dismiss(key) {
        root.closeItem(root.notifications.find(n => n.key === key), false);
    }

    function expire(key) {
        root.closeItem(root.notifications.find(n => n.key === key), true);
    }

    FileView {
        id: policyFile

        path: root.policyPath
        watchChanges: true
        atomicWrites: true
        printErrors: false
        onLoaded: root.loadPolicy()
        onFileChanged: {
            if (root.policySaving) root.policyReloadPending = true;
            else root.beginPolicyReload(false);
        }
        onSaved: {
            root.confirmedDoNotDisturb = root.doNotDisturb;
            root.confirmedPopupTimeoutMs = root.popupTimeoutMs;
            root.policySaving = false;
            if (root.policyReloadPending) {
                root.policyReloadPending = false;
                root.policyState = "loading";
                root.policyDetail = "Reloading notification policy";
                Qt.callLater(policyFile.reload);
            } else {
                root.policyState = "available";
                root.policyDetail = "Managed notification policy is active";
            }
        }
        onSaveFailed: error => {
            root.applyDoNotDisturb(root.confirmedDoNotDisturb);
            root.popupTimeoutMs = root.confirmedPopupTimeoutMs;
            root.policySaving = false;
            if (root.policyReloadPending) {
                root.policyReloadPending = false;
                root.policyState = "loading";
                root.policyDetail = "Reloading notification policy after save error " + error;
                Qt.callLater(policyFile.reload);
            } else {
                root.policyState = "unavailable";
                root.policyDetail = "Notification policy could not be saved (error " + error + ")";
            }
        }
        onLoadFailed: error => {
            if (error === FileViewError.FileNotFound) {
                root.usePolicyDefaults();
                root.policyState = "defaults";
                root.policyDetail = "Default notification policy is active";
                Qt.callLater(root.savePolicy);
            } else {
                root.applyDoNotDisturb(root.confirmedDoNotDisturb);
                root.popupTimeoutMs = root.confirmedPopupTimeoutMs;
                root.dismissNonCriticalPopups();
                root.policyState = "unavailable";
                root.policyDetail = "Notification policy could not be loaded";
            }
        }
    }

    FileView {
        id: historyFile

        property alias notifications: historyAdapter.notifications

        path: root.historyPath
        printErrors: false
        onLoaded: root.loadHistory()
        onLoadFailed: error => {
            if (error === 2) {
                root.saveHistory();
            }
        }

        // qmllint disable unresolved-type
        adapter: JsonAdapter {
            id: historyAdapter

            property var notifications: []
        }
    }

    NotificationServer {
        id: server

        keepOnReload: false
        actionsSupported: true
        bodySupported: true
        bodyMarkupSupported: true
        inlineReplySupported: true
        imageSupported: true
        persistenceSupported: true

        onNotification: notification => root.add(notification)
    }
}
