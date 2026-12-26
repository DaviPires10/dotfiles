pragma Singleton

import Quickshell

// Nerd Font glyph map used by the shell surfaces. Keeping the code points in
// one singleton avoids mixed icon sets and makes replacement trivial.
Singleton {
    readonly property string wifi: "\uf1eb"
    readonly property string bluetooth: "\uf293"
    readonly property string touchpad: "\uf245"
    readonly property string doNotDisturb: "\uf1f6"
    readonly property string volume: "\uf028"
    readonly property string volumeMuted: "\uf026"
    readonly property string microphone: "\uf130"
    readonly property string microphoneMuted: "\uf131"
    readonly property string brightness: "\uf185"
    readonly property string notifications: "\uf0f3"
    readonly property string network: "\uf1eb"
    readonly property string audio: "\uf025"
    readonly property string display: "\uf108"
    readonly property string session: "\uf007"
    readonly property string quickActions: "\uf0e7"
    readonly property string keybinds: "\uf11c"
    readonly property string lock: "\uf023"
    readonly property string sleep: "\uf186"
    readonly property string logout: "\uf08b"
    readonly property string reboot: "\uf2f9"
    readonly property string shutdown: "\uf011"
    readonly property string refresh: "\uf021"
    readonly property string restart: "\uf2f9"
    readonly property string next: "\uf04e"
    readonly property string wallpaper: "\uf03e"
    readonly property string palette: "\uf1fc"
    readonly property string speaker: "\uf028"
    readonly property string check: "\uf00c"
    readonly property string clear: "\uf014"
    readonly property string close: "\uf00d"
    readonly property string back: "\uf053"
    readonly property string chevronRight: "\uf054"
    readonly property string user: "\uf007"
    readonly property string keyboard: "\uf11c"
    readonly property string error: "\uf06a"
}
