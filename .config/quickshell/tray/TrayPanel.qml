import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs.core

pragma ComponentBehavior: Bound

// Always-running StatusNotifier host. Hiding detaches the floating panel from
// the screen while the tray items stay registered and alive in SystemTray.
PopupWindow {
    id: root

    required property var targetWindow

    property bool shown: true

    readonly property var targetScreen: Quickshell.screens.length > 0
        ? Quickshell.screens[0] : null
    readonly property int itemCount: SystemTray.items.values.length
    readonly property int edgeMargin: Theme.spacingXl
    readonly property int panelPadding: Theme.spacingSm
    readonly property int itemSpacing: Theme.spacingXxs
    readonly property int panelWidth: Math.max(1, itemCount) * Theme.trayItemSize
        + Math.max(0, itemCount - 1) * itemSpacing + panelPadding * 2
    readonly property int panelHeight: Theme.trayItemSize + panelPadding * 2
    readonly property int panelX: root.targetScreen
        ? Math.max(root.edgeMargin,
            root.targetScreen.width - root.panelWidth - root.edgeMargin)
        : root.edgeMargin
    readonly property int panelY: Theme.panelHeight + Theme.spacingLg
    readonly property int rowDirection: Qt.RightToLeft

    visible: root.targetWindow !== null && root.targetScreen !== null
        && root.shown && root.itemCount > 0
    implicitWidth: root.panelWidth
    implicitHeight: root.panelHeight
    anchor.window: root.targetWindow
    anchor.rect.x: root.panelX
    anchor.rect.y: root.panelY
    color: Theme.transparent
    grabFocus: false

    Rectangle {
        anchors.fill: parent
        radius: Theme.notificationRadius
        color: Theme.popupBackground
        border.color: Theme.popupBorder
        border.width: Theme.controlBorderWidth
    }

    Row {
        id: trayRow

        anchors.fill: parent
        anchors.margins: root.panelPadding
        spacing: root.itemSpacing
        layoutDirection: root.rowDirection

        Repeater {
            model: SystemTray.items

            delegate: Item {
                id: traySlot

                required property SystemTrayItem modelData
                required property int index

                width: Theme.trayItemSize
                height: Theme.trayItemSize

                Rectangle {
                    anchors.fill: parent
                    radius: Theme.notificationCardRadius
                    color: slotMouse.containsMouse ? Theme.surfaceHover : Theme.transparent
                }

                IconImage {
                    anchors.centerIn: parent
                    source: root.iconSource(traySlot.modelData.icon)
                    implicitSize: Theme.trayIconSize
                }

                MouseArea {
                    id: slotMouse

                    anchors.fill: parent
                    hoverEnabled: true
                    acceptedButtons: Qt.LeftButton | Qt.RightButton

                    onClicked: mouse => {
                        const item = traySlot.modelData;
                        if (mouse.button === Qt.RightButton) {
                            if (item.hasMenu) itemMenu.open();
                            else item.secondaryActivate();
                        } else {
                            if (item.onlyMenu && item.hasMenu) itemMenu.open();
                            else item.activate();
                        }
                    }

                    onWheel: wheel => {
                        traySlot.modelData.scroll(wheel.angleDelta.y, false);
                        wheel.accepted = true;
                    }
                }

                QsMenuAnchor {
                    id: itemMenu

                    menu: traySlot.modelData.menu
                    anchor.window: root.targetWindow
                    anchor.rect.x: root.panelX + root.panelPadding + traySlot.x
                    anchor.rect.y: root.panelY + root.panelHeight + Theme.spacingXxs
                }
            }
        }
    }

    function iconSource(icon) {
        if (!icon) return "";
        if (icon.startsWith("/") || icon.includes("://"))
            return icon;
        return Quickshell.iconPath(icon);
    }
}
