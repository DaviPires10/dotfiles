import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.core

pragma ComponentBehavior: Bound

ClickAwayPopup {
    id: root

    required property var notificationModel

    readonly property int historyWidth: Theme.controlCenterWidth
    readonly property int historyHeight: root.targetScreen
        ? Math.max(240, root.targetScreen.height - Theme.panelHeight - 4) : 600

    visible: root.targetWindow !== null && root.targetScreen !== null
        && root.notificationModel.historyVisible
    escapeTarget: "notifications"
    escapeMethod: "back"
    popupWidth: historyWidth
    popupHeight: historyHeight
    popupX: root.targetScreen
        ? Math.max(0, root.targetScreen.width - historyWidth - Theme.controlCenterX)
        : Theme.controlCenterX
    popupY: Theme.panelHeight + 2
    onDismissed: root.notificationModel.closeHistory()

    onVisibleChanged: {
        if (visible) Qt.callLater(function() { historySurface.forceActiveFocus(); });
    }

    ShellSurface {
        id: historySurface

        anchors.fill: parent
        margin: Theme.spacingLg
        radius: Theme.notificationRadius
        focus: true

        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape) {
                root.notificationModel.goBack();
                event.accepted = true;
            }
        }

        ColumnLayout {
            anchors.fill: parent
            spacing: Theme.popupSpacing

            LargeSurfaceHeader {
                Layout.fillWidth: true
                spacing: Theme.spacingMd
                eyebrow: "Recent activity"
                title: "Notifications"
                subtitle: root.notificationModel.history.length > 0
                    ? root.notificationModel.history.length + " saved / newest first"
                    : "Nothing saved yet"

                ShellButton {
                    label: "Clear"
                    leadingLabel: Icons.clear
                    enabled: root.notificationModel.history.length > 0
                    onActivated: root.notificationModel.clearHistory()
                }

                ShellButton {
                    label: "Close"
                    leadingLabel: Icons.close
                    onActivated: root.notificationModel.closeHistory()
                }
            }

            Text {
                Layout.fillWidth: true
                visible: root.notificationModel.history.length === 0
                text: "No notifications"
                color: Theme.menuMutedText
                font.family: Theme.fontFamily
                font.pixelSize: Theme.smallFontSize
                horizontalAlignment: Text.AlignHCenter
            }

            Item {
                Layout.fillWidth: true
                Layout.fillHeight: true

                Flickable {
                    id: historyFlick

                    anchors.fill: parent
                    anchors.rightMargin: Theme.scaledSize(10)
                    contentWidth: width
                    contentHeight: historyColumn.implicitHeight
                    clip: true
                    boundsBehavior: Flickable.StopAtBounds
                    flickableDirection: Flickable.VerticalFlick

                    ColumnLayout {
                        id: historyColumn

                        width: parent.width
                        spacing: Theme.spacingLg

                        Repeater {
                            model: root.notificationModel.history

                            delegate: Rectangle {
                            id: historyEntry

                            required property var modelData

                            Layout.fillWidth: true
                            Layout.preferredHeight: Math.max(82, historyContent.implicitHeight + 28)
                            radius: Theme.notificationCardRadius
                            color: historyEntry.modelData.urgencyName === "critical" ? Theme.dangerSurface : Theme.surface
                            border.color: historyEntry.modelData.urgencyName === "critical" ? Theme.danger : Theme.popupBorder
                            border.width: Theme.controlBorderWidth

                            RowLayout {
                                anchors.fill: parent
                                anchors.margins: Theme.scaledSize(14)
                                spacing: Theme.spacingXxl

                                Rectangle {
                                    Layout.preferredWidth: Theme.notificationAccentWidth
                                    Layout.fillHeight: true
                                    radius: Theme.notificationAccentRadius
                                    color: historyEntry.modelData.urgencyName === "critical" ? Theme.danger : Theme.accent
                                }

                                NotificationAvatar {
                                    Layout.alignment: Qt.AlignVCenter
                                    imageSource: historyEntry.modelData.image || ""
                                    iconSource: historyEntry.modelData.appIcon || ""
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
                                        text: historyEntry.modelData.appName || "Notification"
                                        color: historyEntry.modelData.urgencyName === "critical" ? Theme.danger : Theme.menuActionText
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.fontCaptionSize
                                        font.bold: true
                                        font.letterSpacing: 0.5
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        text: Qt.formatTime(new Date(historyEntry.modelData.timestamp || Date.now()), "hh:mm")
                                        color: Theme.menuMutedText
                                        font.family: Theme.fontFamily
                                        font.pixelSize: Theme.smallFontSize
                                    }
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: historyEntry.modelData.summary || historyEntry.modelData.urgencyName || ""
                                    color: Theme.popupText
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.bodyFontSize
                                    font.bold: true
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    visible: text.length > 0
                                    text: historyEntry.modelData.body || ""
                                    color: Theme.menuText
                                    font.family: Theme.fontFamily
                                    font.pixelSize: Theme.smallFontSize
                                    wrapMode: Text.WordWrap
                                    maximumLineCount: 3
                                    elide: Text.ElideRight
                                }

                                // Only notifications that are still open keep
                                // working actions.
                                    NotificationActions {
                                        Layout.topMargin: Theme.tightSpacing
                                        actions: root.notificationModel.actionable[historyEntry.modelData.key]
                                            ? root.notificationModel.actionsFor(historyEntry.modelData.key) : []
                                        critical: historyEntry.modelData.urgencyName === "critical"
                                        showDefault: true
                                        onInvoked: identifier => root.notificationModel.invokeAction(historyEntry.modelData.key, identifier)
                                    }
                                }
                            }
                        }
                    }
                }
            }

            PanelScrollBar {
                flickable: historyFlick
                anchors.top: parent.top
                anchors.bottom: parent.bottom
                anchors.right: parent.right
                anchors.rightMargin: Theme.scaledSize(2)
            }
            }
        }
    }
}
