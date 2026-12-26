import QtQuick
import Quickshell
import Quickshell.Io
import qs.core

// Full-screen click-away surface anchored to the shell window. On X11 the
// Quickshell popup maps as an override-redirect normal window, so absolute
// coordinates anchored at 0,0 match the screen rectangle.
PopupWindow {
    id: root

    default property alias popupContent: popupHost.data

    required property var targetWindow

    property int popupX: 0
    property int popupY: Theme.panelHeight
    property int popupWidth: 320
    property int popupHeight: 320

    readonly property var targetScreen: Quickshell.screens.length > 0
        ? Quickshell.screens[0] : null

    signal dismissed

    color: Theme.transparent
    grabFocus: true
    implicitWidth: root.targetScreen ? root.targetScreen.width : 1280
    implicitHeight: root.targetScreen ? root.targetScreen.height : 720

    anchor {
        window: root.targetWindow
        rect.x: 0
        rect.y: 0
    }

    MouseArea {
        anchors.fill: parent
        onClicked: root.dismissed()
    }

    Process {
        id: focusProcess
        command: Commands.helperCommand(["focus-popup"])
        running: false
    }

    Process {
        id: restoreProcess
        command: Commands.helperCommand(["restore-focus"])
        running: false
    }

    onVisibleChanged: {
        if (visible) Qt.callLater(function() { focusProcess.running = true; });
        else Qt.callLater(function() { restoreProcess.running = true; });
    }

    Item {
        id: cardHost

        x: Math.max(0, Math.min(root.popupX, root.width - root.popupWidth))
        y: Math.max(0, Math.min(root.popupY, root.height - root.popupHeight))
        width: Math.min(root.popupWidth, root.width)
        height: Math.min(root.popupHeight, root.height)
        z: 1

        Item {
            id: popupHost

            anchors.fill: parent

            MouseArea {
                anchors.fill: parent
            }
        }
    }
}
