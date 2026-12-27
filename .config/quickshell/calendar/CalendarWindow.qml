import QtQuick
import QtQuick.Layouts
import qs.core

pragma ComponentBehavior: Bound

ClickAwayPopup {
    id: root

    required property var calendarModel

    readonly property int calendarWidth: Theme.scaledSize(340)

    visible: root.targetWindow !== null && root.targetScreen !== null
        && root.calendarModel.visible
    escapeTarget: "calendar"
    escapeMethod: "close"
    popupWidth: root.calendarWidth
    popupHeight: calendarColumn.implicitHeight + Theme.spacingLg * 2
    popupX: Theme.controlCenterX
    popupY: Theme.panelHeight + 2
    onDismissed: root.calendarModel.close()

    onVisibleChanged: {
        if (visible) {
            Qt.callLater(function() { calendarCard.forceActiveFocus(); });
        } else {
            root.keyboardFocus = false;
        }
    }

    ShellSurface {
        id: calendarCard

        anchors.fill: parent
        margin: Theme.spacingLg
        focus: true

        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape) {
                root.calendarModel.close();
            } else if (event.key === Qt.Key_Left) {
                root.calendarModel.changeMonth(-1);
            } else if (event.key === Qt.Key_Right) {
                root.calendarModel.changeMonth(1);
            } else {
                return;
            }
            event.accepted = true;
        }

        ColumnLayout {
            id: calendarColumn

            anchors.fill: parent
            spacing: Theme.spacingSm

            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.spacingSm

                ShellButton {
                    label: ""
                    leadingLabel: Icons.back
                    accessibleDescription: "Previous month"
                    onActivated: root.calendarModel.changeMonth(-1)
                }

                UiText {
                    Layout.fillWidth: true
                    text: root.calendarModel.monthTitle
                    color: Theme.menuText
                    font.pixelSize: Theme.fontSubtitleSize
                    font.bold: true
                    horizontalAlignment: Text.AlignHCenter
                }

                ShellButton {
                    label: ""
                    leadingLabel: Icons.chevronRight
                    accessibleDescription: "Next month"
                    onActivated: root.calendarModel.changeMonth(1)
                }
            }

            GridLayout {
                Layout.fillWidth: true
                columns: 7
                rowSpacing: Theme.spacingSm
                columnSpacing: Theme.spacingSm

                Repeater {
                    model: ["Mon", "Tue", "Wed", "Thu", "Fri", "Sat", "Sun"]

                    delegate: UiText {
                        required property string modelData

                        Layout.fillWidth: true
                        horizontalAlignment: Text.AlignHCenter
                        text: modelData
                        color: Theme.menuMutedText
                        font.pixelSize: Theme.fontBodySmallSize
                    }
                }

                Repeater {
                    model: root.calendarModel.days

                    delegate: Rectangle {
                        required property var modelData

                        Layout.fillWidth: true
                        implicitHeight: Theme.controlHeight
                        radius: Theme.smallRadius
                        color: modelData.today ? Theme.accent : Theme.transparent

                        UiText {
                            anchors.centerIn: parent
                            text: String(parent.modelData.day)
                            color: parent.modelData.today ? Theme.accentText
                                : parent.modelData.current ? Theme.menuText
                                : Theme.menuMutedText
                            opacity: parent.modelData.current ? 1 : 0.55
                        }
                    }
                }
            }

            ShellButton {
                Layout.alignment: Qt.AlignHCenter
                label: "Today"
                onActivated: root.calendarModel.today()
            }
        }
    }
}
