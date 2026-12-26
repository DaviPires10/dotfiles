pragma Singleton

import Quickshell

Singleton {
    readonly property string helper: (Quickshell.env("HOME") || "")
        + "/.local/share/bin/quickshell-controlcenter.sh"

    function helperCommand(args) {
        return ["bash", helper].concat(args || []);
    }
}
