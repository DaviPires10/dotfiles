import QtQuick
import QtQuick.Layouts
import qs.core

// A saved notification card in the history panel. Working actions and inline
// replies stay available only while the owning notification is still open.
Rectangle {
    id: root

    required property var entry
    required property var notificationModel

    signal replyFocusRequested
    signal closeRequested

    Layout.fillWidth: true
    Layout.preferredHeight: Math.max(Theme.scaledSize(82),
        historyContent.implicitHeight + Theme.scaledSize(28))
    radius: Theme.notificationCardRadius
    color: root.entry.urgencyName === "critical" ? Theme.dangerSurface : Theme.surface
    border.color: root.entry.urgencyName === "critical" ? Theme.danger : Theme.popupBorder
    border.width: Theme.controlBorderWidth

    RowLayout {
        anchors.fill: parent
        anchors.margins: Theme.scaledSize(14)
        spacing: Theme.spacingXxl

        Rectangle {
            Layout.preferredWidth: Theme.notificationAccentWidth
            Layout.fillHeight: true
            radius: Theme.notificationAccentRadius
            color: root.entry.urgencyName === "critical" ? Theme.danger : Theme.accent
        }

        NotificationAvatar {
            Layout.alignment: Qt.AlignVCenter
            imageSource: root.entry.image || ""
            iconSource: root.entry.appIcon || ""
        }

        ColumnLayout {
            id: historyContent

            Layout.fillWidth: true
            spacing: Theme.tightSpacing

            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.listSpacing * 2

                Text {
                    Layout.fillWidth: true
                    text: root.entry.appName || "Notification"
                    color: root.entry.urgencyName === "critical" ? Theme.danger : Theme.menuActionText
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontCaptionSize
                    font.bold: true
                    font.letterSpacing: 0.5
                    elide: Text.ElideRight
                }

                Text {
                    text: Qt.formatTime(new Date(root.entry.timestamp || Date.now()), "hh:mm")
                    color: Theme.menuMutedText
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.smallFontSize
                }

                Rectangle {
                    Layout.preferredWidth: Theme.closeButtonSize - Theme.listSpacing
                    Layout.preferredHeight: Theme.closeButtonSize - Theme.listSpacing
                    radius: Theme.controlRadius
                    color: historyCloseMouse.containsMouse
                        ? Theme.controlHoverFill : Theme.transparent
                    border.color: historyCloseMouse.containsMouse
                        ? Theme.controlHoverBorder : Theme.controlNormalBorder
                    border.width: Theme.controlBorderWidth

                    Text {
                        anchors.centerIn: parent
                        text: Icons.close
                        color: historyCloseMouse.containsMouse
                            ? Theme.controlHoverText : Theme.menuMutedText
                        font.family: Theme.iconFontFamily
                        font.pixelSize: Theme.fontBodySmallSize
                    }

                    MouseArea {
                        id: historyCloseMouse

                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.closeRequested()
                    }
                }
            }

            Text {
                Layout.fillWidth: true
                text: root.entry.summary || root.entry.urgencyName || ""
                color: Theme.popupText
                font.family: Theme.fontFamily
                font.pixelSize: Theme.bodyFontSize
                font.bold: true
                elide: Text.ElideRight
            }

            Text {
                Layout.fillWidth: true
                visible: text.length > 0
                text: root.entry.body || ""
                textFormat: Text.StyledText
                color: Theme.menuText
                font.family: Theme.fontFamily
                font.pixelSize: Theme.smallFontSize
                wrapMode: Text.WordWrap
                maximumLineCount: 3
                elide: Text.ElideRight
            }

            NotificationActions {
                Layout.topMargin: Theme.tightSpacing
                actions: root.notificationModel.actionable[root.entry.key]
                    ? root.notificationModel.actionsFor(root.entry.key) : []
                critical: root.entry.urgencyName === "critical"
                showDefault: true
                onInvoked: identifier => root.notificationModel.invokeAction(root.entry.key, identifier)
            }

            InlineReplyRow {
                visible: root.notificationModel.canReply(root.entry.key)
                placeholder: root.notificationModel.replyPlaceholder(root.entry.key)
                onSubmitted: text => root.notificationModel.sendInlineReply(root.entry.key, text)
                onFocusRequested: root.replyFocusRequested()
            }
        }
    }
}
