import QtQuick
import QtQuick.Layouts
import Quickshell.Services.Notifications
import qs.core

Rectangle {
    id: root

    required property var item

    signal dismiss
    signal expired
    signal actionInvoked(string identifier)
    signal replySubmitted(string text)
    signal replyFocusRequested

    readonly property string batteryState: String(root.item.batteryState || "")
    readonly property bool isBattery: root.batteryState.length > 0
    readonly property bool batteryConnected: root.batteryState === "charging"
        || root.batteryState === "full"
    readonly property bool batteryLevelValid: root.item.batteryLevel !== undefined
        && root.item.batteryLevel >= 0
    property color cardColor: root.batteryConnected
        ? Theme.mix(Theme.surface, Theme.success, 0.18)
        : root.item.urgency === NotificationUrgency.Critical ? Theme.dangerSurface : Theme.surface
    property color cardBorderColor: root.batteryConnected ? Theme.success
        : root.item.urgency === NotificationUrgency.Critical ? Theme.danger : Theme.popupBorder
    readonly property color stateColor: root.batteryConnected ? Theme.success
        : root.item.urgency === NotificationUrgency.Critical ? Theme.danger
        : root.batteryState === "low" ? Theme.warning : Theme.accent
    property real animatedLevel: 0
    property string animatedLevelKey: ""

    Layout.fillWidth: true
    Layout.preferredHeight: Math.max(Theme.scaledSize(82), content.implicitHeight + Theme.scaledSize(28))

    opacity: 1.0
    radius: Theme.notificationRadius
    color: root.cardColor
    border.color: root.cardBorderColor
    border.width: Theme.controlBorderWidth

    Behavior on cardColor { ColorAnimation { duration: Theme.animationNormal } }
    Behavior on cardBorderColor { ColorAnimation { duration: Theme.animationNormal } }

    function syncAnimatedLevel() {
        if (!root.isBattery || !root.batteryLevelValid) return;
        if (root.item.key !== root.animatedLevelKey) {
            root.animatedLevelKey = root.item.key;
            root.animatedLevel = root.item.batteryFromLevel !== undefined
                && root.item.batteryFromLevel >= 0
                ? root.item.batteryFromLevel : root.item.batteryLevel;
        }
        if (Theme.reducedMotion) {
            root.animatedLevel = root.item.batteryLevel;
        } else {
            batteryLevelAnimation.restart();
        }
    }

    Component.onCompleted: root.syncAnimatedLevel()

    onItemChanged: {
        root.syncAnimatedLevel();
        if (expiryTimer.running) expiryTimer.restart();
    }

    NumberAnimation {
        id: batteryLevelAnimation

        target: root
        property: "animatedLevel"
        to: root.item.batteryLevel >= 0 ? root.item.batteryLevel : 0
        duration: Theme.reducedMotion ? 0 : 700
        easing.type: Easing.OutCubic
    }

    Timer {
        id: expiryTimer

        interval: Math.max(1, root.item.timeoutMs)
        running: root.item.timeoutMs > 0 && !replyRow.active
        repeat: false
        onTriggered: root.expired()
    }

    // Clicking the body runs the client's default action, when it has one.
    MouseArea {
        anchors.fill: parent
        enabled: root.item.hasDefaultAction === true
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.actionInvoked("default")
    }

    RowLayout {
        id: content

        anchors.fill: parent
        anchors.margins: Theme.scaledSize(14)
        spacing: Theme.spacingXxl

        Rectangle {
            Layout.preferredWidth: Theme.notificationAccentWidth
            Layout.fillHeight: true
            radius: Theme.notificationAccentRadius
            color: root.stateColor

            Behavior on color { ColorAnimation { duration: Theme.animationNormal } }
        }

        NotificationAvatar {
            Layout.alignment: Qt.AlignVCenter
            imageSource: root.item.image || ""
            iconSource: root.item.appIcon || ""
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: Theme.tightSpacing

            Text {
                Layout.fillWidth: true
                text: root.item.appName
                color: root.batteryConnected ? Theme.success
                    : root.item.urgency === NotificationUrgency.Critical ? Theme.danger : Theme.menuActionText
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontCaptionSize
                font.bold: true
                font.letterSpacing: 0.6
                elide: Text.ElideRight

                Behavior on color { ColorAnimation { duration: Theme.animationNormal } }
            }

            Text {
                Layout.fillWidth: true
                text: root.item.summary || root.item.urgencyName
                color: Theme.popupText
                font.family: Theme.fontFamily
                font.pixelSize: Theme.bodyFontSize
                font.bold: true
                elide: Text.ElideRight
            }

            Text {
                Layout.fillWidth: true
                visible: text.length > 0
                text: root.item.body || ""
                textFormat: Text.StyledText
                color: Theme.menuText
                font.family: Theme.fontFamily
                font.pixelSize: Theme.smallFontSize
                wrapMode: Text.WordWrap
                maximumLineCount: 3
                elide: Text.ElideRight
            }

            Rectangle {
                id: batteryTrack

                visible: root.isBattery && root.batteryLevelValid
                Layout.fillWidth: true
                Layout.topMargin: Theme.tightSpacing
                Layout.preferredHeight: Theme.scaledSize(7)
                radius: height / 2
                color: Theme.mix(root.cardColor, Theme.bg, 0.45)
                clip: true

                Rectangle {
                    width: Math.max(0, Math.min(parent.width,
                        parent.width * Math.max(0, Math.min(100, root.animatedLevel)) / 100))
                    height: parent.height
                    radius: height / 2
                    color: root.stateColor

                    Behavior on color { ColorAnimation { duration: Theme.animationNormal } }
                }
            }

            NotificationActions {
                Layout.topMargin: Theme.tightSpacing
                actions: root.item.actions || []
                critical: root.item.urgency === NotificationUrgency.Critical
                onInvoked: identifier => root.actionInvoked(identifier)
            }

            InlineReplyRow {
                id: replyRow

                visible: root.item.hasInlineReply === true
                placeholder: root.item.inlineReplyPlaceholder || "Reply..."
                onSubmitted: text => root.replySubmitted(text)
                onFocusRequested: root.replyFocusRequested()
            }
        }

        Rectangle {
            Layout.preferredWidth: Theme.closeButtonSize - Theme.listSpacing
            Layout.preferredHeight: Theme.closeButtonSize - Theme.listSpacing
            radius: Theme.controlRadius
            color: closeMouse.containsMouse ? Theme.controlHoverFill : Theme.transparent
            border.color: closeMouse.containsMouse ? Theme.controlHoverBorder : Theme.controlNormalBorder
            border.width: Theme.controlBorderWidth

            Text {
                anchors.centerIn: parent
                text: Icons.close
                color: closeMouse.containsMouse ? Theme.controlHoverText : Theme.menuMutedText
                font.family: Theme.iconFontFamily
                font.pixelSize: Theme.fontBodySmallSize
            }

            MouseArea {
                id: closeMouse

                anchors.fill: parent
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.dismiss()
            }
        }
    }
}
