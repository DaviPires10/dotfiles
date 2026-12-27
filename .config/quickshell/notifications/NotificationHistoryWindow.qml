import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.core

pragma ComponentBehavior: Bound

ClickAwayPopup {
    id: root

    required property var notificationModel

    property string expandedGroupKey: ""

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

    function toggleGroup(key) {
        root.expandedGroupKey = root.expandedGroupKey === key ? "" : key;
    }

    onVisibleChanged: {
        if (visible) {
            root.expandedGroupKey = "";
            Qt.callLater(function() { historySurface.forceActiveFocus(); });
        } else {
            root.keyboardFocus = false;
        }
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
                spacing: Theme.spacingSm
                eyebrow: "Recent activity"
                title: "Notifications"
                subtitle: root.notificationModel.history.length > 0
                    ? root.notificationModel.history.length + " saved / "
                        + root.notificationModel.historyGroups.length + " apps"
                    : "Nothing saved yet"

                ShellButton {
                    label: ""
                    leadingLabel: Icons.back
                    accessibleDescription: "Back"
                    onActivated: root.notificationModel.goBack()
                }

                ShellButton {
                    label: "Clear"
                    leadingLabel: Icons.clear
                    labelSpacing: Theme.spacingXs
                    enabled: root.notificationModel.history.length > 0
                    onActivated: root.notificationModel.clearHistory()
                }

                ShellButton {
                    label: ""
                    leadingLabel: Icons.close
                    accessibleDescription: "Close"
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
                            model: root.notificationModel.historyGroups

                            delegate: ColumnLayout {
                                id: historyGroup

                                required property var modelData

                                Layout.fillWidth: true
                                spacing: Theme.spacingSm

                                Rectangle {
                                    Layout.fillWidth: true
                                    visible: historyGroup.modelData.count > 1
                                    implicitHeight: Theme.scaledSize(30)
                                    radius: Theme.smallRadius
                                    color: groupHeaderMouse.containsMouse
                                        ? Theme.controlHoverFill : Theme.controlNormalFill
                                    border.color: groupHeaderMouse.containsMouse
                                        ? Theme.controlHoverBorder : Theme.controlNormalBorder
                                    border.width: Theme.controlBorderWidth

                                    RowLayout {
                                        anchors.fill: parent
                                        anchors.leftMargin: Theme.spacingMd
                                        anchors.rightMargin: Theme.spacingMd
                                        spacing: Theme.spacingSm

                                        IconText {
                                            text: Icons.notifications
                                            color: Theme.accent
                                            font.pixelSize: Theme.fontBodySmallSize
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: historyGroup.modelData.appName
                                            color: Theme.menuActionText
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Theme.fontBodySmallSize
                                            font.bold: true
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            text: historyGroup.modelData.count + " notifications"
                                            color: Theme.textMuted
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Theme.fontCaptionSize
                                        }

                                        Text {
                                            text: root.expandedGroupKey === historyGroup.modelData.key
                                                ? "Hide" : "Show all"
                                            color: Theme.text
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Theme.fontCaptionSize
                                            font.bold: true
                                        }
                                    }

                                    MouseArea {
                                        id: groupHeaderMouse

                                        anchors.fill: parent
                                        hoverEnabled: true
                                        cursorShape: Qt.PointingHandCursor
                                        onClicked: root.toggleGroup(historyGroup.modelData.key)
                                    }
                                }

                                Repeater {
                                    model: historyGroup.modelData.count > 1
                                            && root.expandedGroupKey !== historyGroup.modelData.key
                                        ? historyGroup.modelData.items.slice(0, 1)
                                        : historyGroup.modelData.items

                                    delegate: NotificationHistoryEntry {
                                        required property var modelData

                                        entry: modelData
                                        notificationModel: root.notificationModel
                                        onReplyFocusRequested: root.requestKeyboardFocus()
                                        onCloseRequested: root.notificationModel.removeHistory(modelData.key)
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
