import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.core

pragma ComponentBehavior: Bound

PopupWindow {
    id: root

    required property var notificationModel
    required property var targetWindow

    readonly property var targetScreen: Quickshell.screens.length > 0
        ? Quickshell.screens[0] : null
    readonly property int edgeMargin: 10
    readonly property int popupWidth: Math.min(Theme.scaledSize(400),
        root.targetScreen ? Math.max(1, root.targetScreen.width - edgeMargin * 2) : Theme.scaledSize(400))
    readonly property int maximumHeight: root.targetScreen
        ? Math.max(1, root.targetScreen.height - Theme.panelHeight - edgeMargin * 2) : 240

    visible: root.targetWindow !== null && root.targetScreen !== null
        && root.notificationModel.notifications.length > 0
    implicitWidth: popupWidth
    implicitHeight: Math.min(notificationsColumn.implicitHeight, maximumHeight)
    anchor.window: root.targetWindow
    anchor.rect.x: root.targetScreen
        ? Math.max(edgeMargin, root.targetScreen.width - popupWidth - edgeMargin)
        : edgeMargin
    anchor.rect.y: root.targetScreen
        ? Math.max(edgeMargin, root.targetScreen.height - root.implicitHeight - edgeMargin)
        : edgeMargin
    color: Theme.transparent
    grabFocus: false

    Flickable {
        id: viewport
        objectName: "notificationViewport"
        anchors.fill: parent
        anchors.rightMargin: Theme.scaledSize(10)
        contentWidth: width
        contentHeight: notificationsColumn.implicitHeight
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        flickableDirection: Flickable.VerticalFlick
        onVisibleChanged: if (visible) contentY = 0

        ColumnLayout {
            id: notificationsColumn

            width: viewport.width
            opacity: 1.0
            spacing: Theme.spacingLg

            Repeater {
                model: root.notificationModel.notifications

                delegate: NotificationCard {
                    id: notificationCard

                    required property var modelData

                    item: notificationCard.modelData
                    onDismiss: root.notificationModel.dismiss(notificationCard.modelData.key)
                    onExpired: root.notificationModel.expire(notificationCard.modelData.key)
                    onActionInvoked: identifier => root.notificationModel.invokeAction(notificationCard.modelData.key, identifier)
                }
            }
        }
    }

    PanelScrollBar {
        flickable: viewport
        anchors.top: parent.top
        anchors.bottom: parent.bottom
        anchors.right: parent.right
        anchors.rightMargin: Theme.scaledSize(2)
    }
}
