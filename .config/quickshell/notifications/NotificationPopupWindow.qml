import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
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
    property bool replyFocus: false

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
    grabFocus: root.replyFocus
    onVisibleChanged: {
        if (!visible) {
            root.replyFocus = false;
            restoreFocusProcess.running = false;
            restoreFocusProcess.running = true;
        }
    }

    Process {
        id: replyFocusProcess

        command: Commands.helperCommand(["focus-popup"])
        running: false
    }

    Process {
        id: restoreFocusProcess

        command: Commands.helperCommand(["restore-focus"])
        running: false
    }

    function requestReplyFocus() {
        root.replyFocus = true;
        replyFocusProcess.running = false;
        replyFocusProcess.running = true;
        if (root._backingWindow && root._backingWindow.requestActivate)
            root._backingWindow.requestActivate();
    }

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
                model: root.notificationModel.notificationGroups

                delegate: ColumnLayout {
                    id: notificationGroup

                    required property var modelData

                    Layout.fillWidth: true
                    spacing: Theme.spacingXs

                    Rectangle {
                        Layout.fillWidth: true
                        visible: notificationGroup.modelData.count > 1
                        implicitHeight: Theme.scaledSize(24)
                        radius: Theme.smallRadius
                        color: Theme.controlNormalFill
                        border.color: Theme.controlNormalBorder
                        border.width: Theme.controlBorderWidth

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Theme.spacingMd
                            anchors.rightMargin: Theme.spacingMd
                            spacing: Theme.spacingSm

                            Text {
                                Layout.fillWidth: true
                                text: notificationGroup.modelData.appName
                                color: Theme.menuActionText
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontCaptionSize
                                font.bold: true
                                elide: Text.ElideRight
                            }

                            Text {
                                text: notificationGroup.modelData.count + " notifications"
                                color: Theme.textMuted
                                font.family: Theme.fontFamily
                                font.pixelSize: Theme.fontCaptionSize
                            }
                        }
                    }

                    Repeater {
                        model: notificationGroup.modelData.items

                        delegate: NotificationCard {
                            id: notificationCard

                            required property var modelData

                            Layout.fillWidth: true
                            item: notificationCard.modelData
                            onDismiss: root.notificationModel.dismiss(notificationCard.modelData.key)
                            onExpired: root.notificationModel.expire(notificationCard.modelData.key)
                            onActionInvoked: identifier => root.notificationModel.invokeAction(notificationCard.modelData.key, identifier)
                            onReplySubmitted: text => root.notificationModel.sendInlineReply(notificationCard.modelData.key, text)
                            onReplyFocusRequested: root.requestReplyFocus()
                        }
                    }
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
