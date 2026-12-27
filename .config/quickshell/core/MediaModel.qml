pragma Singleton

import QtQuick
import Quickshell
import Quickshell.Services.Mpris

Singleton {
    id: root

    property string selectedKey: ""

    readonly property var players: root.usablePlayers(Mpris.players.values)
    readonly property var current: root.resolveCurrent(root.players)
    readonly property int currentIndex: root.indexOf(root.current)
    readonly property int playerCount: root.players.length

    function isProxy(player) {
        return String(player && player.dbusName || "").toLowerCase().includes("playerctld");
    }

    function usablePlayers(list) {
        const items = list || [];
        const real = [];
        for (let i = 0; i < items.length; i++) {
            if (items[i] && !root.isProxy(items[i])) real.push(items[i]);
        }
        if (real.length > 0) return real;
        const fallback = [];
        for (let i = 0; i < items.length; i++) {
            if (items[i]) fallback.push(items[i]);
        }
        return fallback;
    }

    function keyFor(player) {
        return String(player && player.dbusName || "")
            || String(player && player.identity || "");
    }

    function indexOf(player) {
        if (!player) return -1;
        const list = root.players;
        const key = root.keyFor(player);
        for (let i = 0; i < list.length; i++) {
            if (root.keyFor(list[i]) === key) return i;
        }
        return -1;
    }

    function resolveCurrent(list) {
        const items = list || [];
        if (items.length === 0) return null;
        if (root.selectedKey.length > 0) {
            for (let i = 0; i < items.length; i++) {
                if (root.keyFor(items[i]) === root.selectedKey) return items[i];
            }
        }
        for (let i = 0; i < items.length; i++) {
            if (items[i].isPlaying === true) return items[i];
        }
        return items[0];
    }

    function selectByKey(key) {
        const value = String(key || "");
        const list = root.players;
        for (let i = 0; i < list.length; i++) {
            const player = list[i];
            if (root.keyFor(player) === value || String(player.identity || "") === value) {
                root.selectedKey = root.keyFor(player);
                return player;
            }
        }
        return null;
    }

    function cycle(direction, notify) {
        const list = root.players;
        if (list.length === 0) return null;
        let index = root.indexOf(root.current);
        if (index < 0) index = 0;
        const step = direction < 0 ? -1 : 1;
        const chosen = list[(index + step + list.length) % list.length];
        root.selectedKey = root.keyFor(chosen);
        if (notify !== false) root.notifyPlayer(chosen);
        return chosen;
    }

    function playerName(player) {
        return player
            ? (String(player.identity || "") || String(player.dbusName || "")) : "";
    }

    function trackTitle(player) {
        if (!player) return "";
        return String(player.trackTitle || "") || String(player.identity || "Unknown track");
    }

    function trackArtist(player) {
        if (!player) return "";
        return String(player.trackArtist || "") || String(player.trackAlbum || "")
            || String(player.identity || "");
    }

    function notifyPlayer(player) {
        if (!player) return;
        const title = root.trackTitle(player);
        const artist = root.trackArtist(player);
        const name = root.playerName(player);
        const index = root.indexOf(player);
        const position = index >= 0 ? (index + 1) + "/" + root.players.length : "";
        const artUrl = String(player.trackArtUrl || "");
        Quickshell.execDetached([
            (Quickshell.env("HOME") || "") + "/.local/share/bin/media-notify.sh",
            title, artist, name, position, artUrl
        ]);
    }
}
