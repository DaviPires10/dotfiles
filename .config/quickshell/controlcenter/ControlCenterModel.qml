import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

Scope {
    id: root

    readonly property var pages: ["overview", "network", "bluetooth", "audio", "session", "actions"]
    readonly property string cacheDir: (Quickshell.env("XDG_CACHE_HOME") || (Quickshell.env("HOME") + "/.cache")) + "/quickshell"
    readonly property string restorePath: root.cacheDir + "/controlcenter-restore.json"

    property bool visible: false
    property string page: "overview"
    property bool busy: false
    property string message: ""
    property bool messageIsError: false

    property bool wifiEnabled: false
    property bool wifiSearching: false
    property string wifiSsid: ""
    property string wifiDevice: ""
    property var networks: []

    property bool bluetoothPowered: false
    property bool bluetoothSearching: false
    property bool bluetoothDiscovering: false
    property var btDevices: []

    property int volume: 0
    property bool volumeMuted: false
    property string sinkName: ""
    property string sinkDescription: ""
    property string sinkType: "speaker"
    property string sinkDeviceName: ""
    readonly property string sinkLabel: root.sinkType === "bluetooth"
        ? (root.sinkDeviceName.length > 0 ? "Bluetooth · " + root.sinkDeviceName : "Bluetooth")
        : root.sinkType === "headphones" ? "Headphones"
        : (root.sinkDescription.length > 0 ? root.sinkDescription : "Default output")
    readonly property string sinkSummary: root.sinkType === "bluetooth" || root.sinkType === "headphones"
        ? (root.volumeMuted ? root.sinkLabel + " · Muted" : root.sinkLabel)
        : (root.volumeMuted ? "Muted"
            : (root.sinkDescription.length > 0 ? root.sinkDescription : root.volume + "%"))
    property int micVolume: 0
    property bool micMuted: false
    property string sourceName: ""
    property string sourceDescription: ""
    property var sinks: []
    property var sources: []

    property bool airplaneMode: false
    property int brightness: -1
    property int pendingVolume: -1
    property real pendingVolumeAt: 0
    property int pendingMicVolume: -1
    property real pendingMicVolumeAt: 0
    property int pendingBrightness: -1
    property real pendingBrightnessAt: 0
    property string powerProfile: ""
    property var powerProfiles: []
    property string hostname: ""
    property string username: ""

    property bool snapshotQueued: false
    property real lastSnapshotAt: 0
    property int scanPolls: 0
    property int rescanPolls: 0
    property int settlePolls: 0

    function open() {
        root.visible = true;
        root.page = "overview";
        root.message = "";
        root.messageIsError = false;
        root.refreshIfStale(30000);
        root.startWatch();
    }

    function close() {
        root.visible = false;
        root.page = "overview";
        root.message = "";
        root.messageIsError = false;
        root.scanPolls = 0;
        root.rescanPolls = 0;
        root.settlePolls = 0;
        root.wifiSearching = false;
        root.bluetoothSearching = false;
        root.stopWatch();
    }

    // Escape backs out of any subpage before closing the control center.
    function goBack() {
        if (root.page !== "overview") {
            root.setPage("overview");
            return;
        }
        root.close();
    }

    function toggle() {
        if (root.visible) root.close();
        else root.open();
    }

    function openPage(name) {
        if (root.pages.indexOf(name) < 0) name = "overview";
        root.visible = true;
        root.page = name;
        root.message = "";
        root.messageIsError = false;
        root.refreshIfStale(30000);
        root.startWatch();
    }

    function togglePage(name) {
        if (root.pages.indexOf(name) < 0) name = "overview";
        if (root.visible && root.page === name) {
            root.close();
            return;
        }
        root.openPage(name);
    }

    function setPage(name) {
        if (root.pages.indexOf(name) < 0) name = "overview";
        root.page = name;
        root.message = "";
        root.messageIsError = false;
        root.refreshIfStale(30000);
        root.startWatch();
    }

    function startWatch() {
        if (!watchProcess.running) watchStartTimer.restart();
    }

    function stopWatch() {
        watchStartTimer.stop();
        watchRestart.stop();
        if (watchProcess.running) watchProcess.running = false;
    }

    function refresh() {
        if (snapshotProcess.running) {
            root.snapshotQueued = true;
            return;
        }
        snapshotProcess.running = true;
    }

    // A prewarmed snapshot is already fresh; opening the panel shouldn't
    // spawn another batch of probes unless the cache has actually aged out.
    function refreshIfStale(maxAgeMs) {
        if (snapshotProcess.running) return;
        if (root.lastSnapshotAt > 0
                && Date.now() - root.lastSnapshotAt < maxAgeMs)
            return;
        root.refresh();
    }

    // Keep an optimistic slider value until the watcher confirms it. Stale
    // live events and snapshots in flight during a drag must not snap it back.
    function adoptVolume(value) {
        const incoming = Math.round(value);
        if (root.pendingVolume >= 0) {
            const fresh = Date.now() - root.pendingVolumeAt < 3000;
            if (fresh && incoming !== root.pendingVolume) return;
            root.pendingVolume = -1;
            root.pendingVolumeAt = 0;
        }
        root.volume = incoming;
    }

    function adoptMicVolume(value) {
        const incoming = Math.round(value);
        if (root.pendingMicVolume >= 0) {
            const fresh = Date.now() - root.pendingMicVolumeAt < 3000;
            if (fresh && incoming !== root.pendingMicVolume) return;
            root.pendingMicVolume = -1;
            root.pendingMicVolumeAt = 0;
        }
        root.micVolume = incoming;
    }

    function adoptBrightness(value) {
        const incoming = Math.round(value);
        if (root.pendingBrightness >= 0) {
            const fresh = Date.now() - root.pendingBrightnessAt < 3000;
            if (fresh && incoming !== root.pendingBrightness) return;
            root.pendingBrightness = -1;
            root.pendingBrightnessAt = 0;
        }
        root.brightness = incoming;
    }

    function clearPendingLevels() {
        root.pendingVolume = -1;
        root.pendingVolumeAt = 0;
        root.pendingMicVolume = -1;
        root.pendingMicVolumeAt = 0;
        root.pendingBrightness = -1;
        root.pendingBrightnessAt = 0;
    }

    function applySnapshot(text) {
        const nextNetworks = [];
        const nextDevices = [];
        const nextSinks = [];
        const nextSources = [];

        let wifiOn = false, wifiSsid = "", wifiDev = "";
        let btOn = false, btDiscovering = false;
        let vol = 0, volMuted = false, sink = "", sinkDesc = "", sinkType = "speaker", sinkDevice = "";
        let micVol = 0, micMuted = false, source = "", sourceDesc = "";
        let bright = -1, airplane = false, powerActive = "", powerAvailable = "";
        let host = "", user = "";

        const lines = String(text || "").split("\n");
        for (let i = 0; i < lines.length; i++) {
            const line = lines[i];
            if (line.length === 0) continue;
            const f = line.split("\t");
            switch (f[0]) {
            case "wifi":
                wifiOn = f[1] === "1";
                wifiSsid = f[2] || "";
                wifiDev = f[3] || "";
                break;
            case "network":
                if (!f[2]) break;
                nextNetworks.push({
                    "inUse": f[1] === "1",
                    "ssid": f[2],
                    "signal": parseInt(f[3], 10) || 0,
                    "security": f[4] || "",
                    "saved": f[5] === "1"
                });
                break;
            case "bluetooth":
                btOn = f[1] === "1";
                btDiscovering = f[2] === "1";
                break;
            case "bt":
                if (!f[1]) break;
                nextDevices.push({
                    "mac": f[1],
                    "name": f[2] || f[1],
                    "paired": f[3] === "1",
                    "connected": f[4] === "1",
                    "kind": f[5] || "unknown"
                });
                break;
            case "audio":
                vol = parseInt(f[1], 10) || 0;
                volMuted = f[2] === "1";
                sink = f[3] || "";
                sinkDesc = f[4] || "";
                sinkType = f[5] || "speaker";
                sinkDevice = f[6] || "";
                break;
            case "mic":
                micVol = parseInt(f[1], 10) || 0;
                micMuted = f[2] === "1";
                source = f[3] || "";
                sourceDesc = f[4] || "";
                break;
            case "sink":
                if (!f[1]) break;
                nextSinks.push({
                    "name": f[1],
                    "description": f[2] || f[1],
                    "isDefault": f[3] === "1",
                    "type": f[4] || "speaker",
                    "deviceName": f[5] || ""
                });
                break;
            case "source":
                if (!f[1]) break;
                nextSources.push({"name": f[1], "description": f[2] || f[1], "isDefault": f[3] === "1"});
                break;
            case "brightness":
                bright = parseInt(f[1], 10);
                if (isNaN(bright)) bright = -1;
                break;
            case "airplane":
                airplane = f[1] === "1";
                break;
            case "power":
                powerActive = f[1] || "";
                powerAvailable = f[2] || "";
                break;
            case "host":
                host = f[1] || "";
                user = f[2] || "";
                break;
            }
        }

        nextNetworks.sort((a, b) => (Number(b.inUse) - Number(a.inUse)) || (b.signal - a.signal));
        nextDevices.sort((a, b) => (Number(b.connected) - Number(a.connected))
            || (Number(b.paired) - Number(a.paired)) || a.name.localeCompare(b.name));

        root.wifiEnabled = wifiOn;
        root.wifiSsid = wifiSsid;
        root.wifiDevice = wifiDev;
        root.networks = nextNetworks;
        if (!wifiOn || nextNetworks.length > 0) root.wifiSearching = false;

        root.bluetoothPowered = btOn;
        root.bluetoothDiscovering = btDiscovering;
        root.btDevices = nextDevices;
        if (!btOn || btDiscovering) root.bluetoothSearching = false;
        root.adoptVolume(vol);
        root.volumeMuted = volMuted;
        root.sinkName = sink;
        root.sinkDescription = sinkDesc;
        root.sinkType = sinkType;
        root.sinkDeviceName = sinkDevice;
        root.adoptMicVolume(micVol);
        root.micMuted = micMuted;
        root.sourceName = source;
        root.sourceDescription = sourceDesc;
        root.sinks = nextSinks;
        root.sources = nextSources;
        root.adoptBrightness(bright);
        root.airplaneMode = airplane;
        const available = powerAvailable.length > 0 ? powerAvailable.split(",") : [];
        root.powerProfiles = ["performance", "balanced", "power-saver"]
            .filter(profile => available.indexOf(profile) >= 0);
        root.powerProfile = powerActive;
        root.hostname = host;
        root.username = user;
    }

    function applyLiveLine(line) {
        const f = String(line || "").split("\t");
        if (f.length === 0 || !f[0]) return;
        switch (f[0]) {
        case "audio":
            root.adoptVolume(parseInt(f[1], 10) || 0);
            root.volumeMuted = f[2] === "1";
            root.sinkName = f[3] || "";
            root.sinkDescription = f[4] || "";
            root.sinkType = f[5] || "speaker";
            root.sinkDeviceName = f[6] || "";
            break;
        case "mic":
            root.adoptMicVolume(parseInt(f[1], 10) || 0);
            root.micMuted = f[2] === "1";
            root.sourceName = f[3] || "";
            root.sourceDescription = f[4] || "";
            break;
        case "brightness": {
            const bright = parseInt(f[1], 10);
            root.adoptBrightness(isNaN(bright) ? -1 : bright);
            break;
        }
        case "wifi":
            root.wifiEnabled = f[1] === "1";
            root.wifiSsid = f[2] || "";
            root.wifiDevice = f[3] || "";
            if (!root.wifiEnabled || root.wifiSsid.length > 0)
                root.wifiSearching = false;
            break;
        case "bluetooth":
            root.bluetoothPowered = f[1] === "1";
            root.bluetoothDiscovering = f[2] === "1";
            if (!root.bluetoothPowered || root.bluetoothDiscovering)
                root.bluetoothSearching = false;
            break;
        case "airplane":
            root.airplaneMode = f[1] === "1";
            break;
        case "power":
            root.powerProfile = f[1] || "";
            break;
        }
    }

    // The restart helper replaces this shell process, so remember to reopen
    // the panel after restart; reloads always land on the main overview.
    function rememberForRestart() {
        if (!root.visible) return;
        restoreAdapter.visible = true;
        restoreAdapter.page = "overview";
        restoreFile.writeAdapter();
    }

    function restoreAfterRestart() {
        if (!restoreAdapter.visible) return;
        Quickshell.execDetached(["rm", "-f", root.restorePath]);
        root.openPage("overview");
    }

    function runAction(args) {
        if (root.busy) return;
        root.busy = true;
        root.snapshotQueued = false;
        root.message = "";
        root.messageIsError = false;
        if (args[0] === "action" && args[1] === "restart-quickshell")
            root.rememberForRestart();
        actionProcess.lastLabel = args[0] || "";
        actionProcess.command = Commands.helperCommand(args);
        actionProcess.running = true;
    }

    function afterAction(label) {
        if (label === "wifi-rescan") {
            root.rescanPolls = 4;
        } else if (label === "bt-scan") {
            root.scanPolls = 4;
        } else if (label === "wifi-toggle" || label === "airplane-toggle") {
            // Reconnect after radio on takes several seconds; keep sampling
            // until the panel reflects the live SSID and network list.
            root.settlePolls = Math.max(root.settlePolls, 12);
        } else if (label === "bt-toggle") {
            root.settlePolls = Math.max(root.settlePolls, 8);
        } else if (label === "wifi-connect" || label === "wifi-disconnect"
                   || label === "wifi-password" || label === "wifi-forget"
                   || label === "bt-connect" || label === "bt-disconnect"
                   || label === "bt-pair" || label === "bt-forget") {
            root.settlePolls = Math.max(root.settlePolls, 6);
        }
    }

    function toggleWifi() {
        if (root.busy) return;
        const enabling = !root.wifiEnabled;
        root.wifiEnabled = enabling;
        root.wifiSearching = enabling;
        root.runAction(["wifi-toggle"]);
    }
    function rescanWifi() { root.runAction(["wifi-rescan"]); }
    function connectWifi(ssid, password) {
        const args = ["wifi-connect", ssid];
        if (password && password.length > 0) args.push(password);
        root.runAction(args);
    }
    function disconnectWifi() { root.runAction(["wifi-disconnect"]); }
    function changeWifiPassword(ssid, password) {
        root.runAction(["wifi-password", ssid, password]);
    }
    function forgetWifi(ssid) { root.runAction(["wifi-forget", ssid]); }

    function toggleBluetooth() {
        if (root.busy) return;
        const enabling = !root.bluetoothPowered;
        root.bluetoothPowered = enabling;
        root.bluetoothSearching = enabling;
        root.runAction(["bt-toggle"]);
    }
    function startBluetoothScan() { root.runAction(["bt-scan"]); }
    function btConnect(mac) { root.runAction(["bt-connect", mac]); }
    function btDisconnect(mac) { root.runAction(["bt-disconnect", mac]); }
    function btPair(mac) { root.runAction(["bt-pair", mac]); }
    function btForget(mac) { root.runAction(["bt-forget", mac]); }

    function setVolume(value) {
        if (root.busy) return;
        const rounded = Math.round(value);
        root.volume = rounded;
        root.pendingVolume = rounded;
        root.pendingVolumeAt = Date.now();
        root.runAction(["audio-volume", String(rounded)]);
    }
    function toggleVolumeMute() {
        if (root.busy) return;
        root.volumeMuted = !root.volumeMuted;
        root.runAction(["audio-mute-toggle"]);
    }
    function setMicVolume(value) {
        if (root.busy) return;
        const rounded = Math.round(value);
        root.micVolume = rounded;
        root.pendingMicVolume = rounded;
        root.pendingMicVolumeAt = Date.now();
        root.runAction(["mic-volume", String(rounded)]);
    }
    function toggleMicMute() {
        if (root.busy) return;
        root.micMuted = !root.micMuted;
        root.runAction(["mic-mute-toggle"]);
    }
    function setSink(name) { root.runAction(["sink-set", name]); }
    function setSource(name) { root.runAction(["source-set", name]); }

    function setBrightness(value) {
        if (root.busy) return;
        const rounded = Math.round(value);
        root.brightness = rounded;
        root.pendingBrightness = rounded;
        root.pendingBrightnessAt = Date.now();
        root.runAction(["brightness", String(rounded)]);
    }
    function toggleAirplane() {
        if (root.busy) return;
        const enabling = !root.airplaneMode;
        root.airplaneMode = enabling;
        if (enabling) {
            root.wifiEnabled = false;
            root.wifiSearching = false;
            root.bluetoothPowered = false;
            root.bluetoothSearching = false;
        } else {
            root.wifiSearching = true;
            root.bluetoothSearching = true;
        }
        root.runAction(["airplane-toggle"]);
    }
    function setPowerProfile(profile) {
        if (root.busy || !profile || profile === root.powerProfile) return;
        root.powerProfile = profile;
        root.runAction(["power-profile", profile]);
    }
    function sessionAction(action) { root.runAction(["session", action]); }
    function runQuickAction(id) { root.runAction(["action", id]); }

    Process {
        id: snapshotProcess
        command: Commands.helperCommand(["snapshot"])
        running: false
        stdout: StdioCollector { id: snapshotOutput }
        stderr: StdioCollector { id: snapshotError }
        onExited: (exitCode, exitStatus) => {
            if (exitStatus === 0 && exitCode === 0) {
                root.applySnapshot(snapshotOutput.text);
                root.lastSnapshotAt = Date.now();
            } else {
                const detail = snapshotError.text.trim();
                root.message = detail.length > 0 ? detail : "Unable to read system state";
                root.messageIsError = true;
            }
            if (root.snapshotQueued) {
                root.snapshotQueued = false;
                Qt.callLater(root.refresh);
            }
        }
    }

    // Streaming watcher: audio events arrive via pactl subscribe, brightness
    // from sysfs, and radio/power states on a short poll. It only runs while
    // the panel is open so the idle shell stays quiet.
    Process {
        id: watchProcess
        command: Commands.helperCommand(["live-watch"])
        running: false
        stdout: SplitParser {
            onRead: data => root.applyLiveLine(data)
        }
        onExited: (exitCode, exitStatus) => {
            if (root.visible) watchRestart.restart();
        }
    }

    // Let the panel paint before spawning the watcher, so opening the control
    // center doesn't contend with Python's startup burst.
    Timer {
        id: watchStartTimer
        interval: 120
        repeat: false
        onTriggered: {
            if (root.visible && !watchProcess.running)
                watchProcess.running = true;
        }
    }

    Timer {
        id: watchRestart
        interval: 500
        repeat: false
        onTriggered: {
            if (root.visible && !watchProcess.running)
                watchProcess.running = true;
        }
    }

    Process {
        id: actionProcess
        command: ["true"]
        running: false
        property string lastLabel: ""
        stdout: StdioCollector { id: actionOutput }
        stderr: StdioCollector { id: actionError }
        onExited: (exitCode, exitStatus) => {
            root.busy = false;
            const label = actionProcess.lastLabel;
            const out = actionOutput.text.trim();
            const err = actionError.text.trim();
            const liveLabels = ["audio-volume", "audio-mute-toggle",
                "mic-volume", "mic-mute-toggle", "brightness", "power-profile"];
            if (exitStatus === 0 && exitCode === 0) {
                // Successful toggles are reflected by the widgets themselves;
                // keep the panel clear of transient "Option on/off" banners.
                root.message = "";
                root.messageIsError = false;
                root.afterAction(label);
            } else {
                root.message = err.length > 0 ? err : (out.length > 0 ? out : "Action failed");
                root.messageIsError = true;
                root.wifiSearching = false;
                root.bluetoothSearching = false;
                root.clearPendingLevels();
            }
            // Audio, brightness and power state arrive through the watcher;
            // skipping the full snapshot keeps those clicks from churning
            // every widget in the panel.
            if (exitStatus !== 0 || exitCode !== 0 || liveLabels.indexOf(label) < 0)
                root.refresh();
        }
    }

    FileView {
        id: restoreFile

        path: root.restorePath
        printErrors: false
        onLoaded: root.restoreAfterRestart()

        // qmllint disable unresolved-type
        adapter: JsonAdapter {
            id: restoreAdapter

            property bool visible: false
            property string page: "overview"
        }
    }

    Component.onCompleted: {
        Quickshell.execDetached(["mkdir", "-p", root.cacheDir]);
    }

    // Delay the first prewarm so shell launch isn't competing with a snapshot.
    Timer {
        interval: 1200
        repeat: false
        running: true
        onTriggered: {
            if (!root.visible && root.lastSnapshotAt === 0)
                root.refresh();
        }
    }

    Timer {
        interval: 20000
        repeat: true
        running: true
        onTriggered: {
            if (!root.visible && !root.busy)
                root.refresh();
        }
    }

    Timer {
        interval: 2500
        repeat: true
        running: root.scanPolls > 0
        onTriggered: {
            root.scanPolls -= 1;
            root.refresh();
        }
    }

    Timer {
        interval: 2000
        repeat: true
        running: root.rescanPolls > 0
        onTriggered: {
            root.rescanPolls -= 1;
            root.refresh();
        }
    }

    Timer {
        interval: 1500
        repeat: true
        running: root.settlePolls > 0
        onTriggered: {
            root.settlePolls -= 1;
            if (root.settlePolls <= 0) {
                root.settlePolls = 0;
                root.wifiSearching = false;
                root.bluetoothSearching = false;
            }
            root.refresh();
        }
    }

    Timer {
        interval: 5000
        repeat: true
        running: root.visible && !root.busy
            && (root.page === "network" || root.page === "bluetooth")
        onTriggered: root.refresh()
    }
}
