import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// Floating popup panel anchored to the shell's 1x1 top-left anchor window.
// The window is sized to the panel itself so everything outside remains
// clickable and keyboard input stays with the active window.
PopupWindow {
    id: root

    default property alias popupContent: popupHost.data

    required property var targetWindow

    property int popupX: 0
    property int popupY: Theme.panelHeight
    property int popupWidth: 320
    property int popupHeight: 320
    property bool dismissOnOutsideClick: false
    property string escapeTarget: ""
    property string escapeMethod: "close"
    property bool keyboardFocus: false

    readonly property var targetScreen: Quickshell.screens.length > 0
        ? Quickshell.screens[0] : null
    readonly property int screenWidth: root.targetScreen ? root.targetScreen.width : root.popupWidth
    readonly property int screenHeight: root.targetScreen ? root.targetScreen.height : root.popupHeight
    readonly property int panelWidth: Math.min(root.popupWidth, root.screenWidth)
    readonly property int panelHeight: Math.min(root.popupHeight, root.screenHeight)
    readonly property int panelX: Math.max(0, Math.min(root.popupX, root.screenWidth - root.panelWidth))
    readonly property int panelY: Math.max(0, Math.min(root.popupY, root.screenHeight - root.panelHeight))

    signal dismissed

    function requestKeyboardFocus() {
        root.keyboardFocus = true;
        if (root._backingWindow && root._backingWindow.requestActivate)
            root._backingWindow.requestActivate();
    }

    color: Theme.transparent
    grabFocus: root.keyboardFocus
    implicitWidth: root.panelWidth
    implicitHeight: root.panelHeight

    anchor {
        window: root.targetWindow
        rect.x: root.panelX
        rect.y: root.panelY
    }

    Process {
        id: popupWatch
        command: Commands.helperCommand([
            "watch-popup", root.escapeTarget, root.escapeMethod,
            String(root.panelX), String(root.panelY),
            String(root.panelWidth), String(root.panelHeight)
        ])
        running: false
    }

    Process {
        id: restoreProcess
        command: Commands.helperCommand(["restore-focus"])
        running: false
    }

    onVisibleChanged: {
        if (visible && root.escapeTarget.length > 0) {
            Qt.callLater(function() {
                if (root.visible) popupWatch.running = true;
            });
        } else {
            popupWatch.running = false;
            if (!visible) Qt.callLater(function() {
                if (!root.visible) restoreProcess.running = true;
            });
        }
    }

    Item {
        id: popupHost

        anchors.fill: parent
    }
}
