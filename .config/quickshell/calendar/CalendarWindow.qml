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
                        id: dayCell

                        required property var modelData

                        property bool hovered: dayMouse.containsMouse

                        Layout.fillWidth: true
                        implicitHeight: Theme.controlHeight
                        radius: Theme.smallRadius
                        color: modelData.selected ? Theme.accent
                            : modelData.today ? Theme.controlSelectedFill
                            : hovered ? Theme.controlHoverFill
                            : Theme.transparent
                        border.color: modelData.today && !modelData.selected
                            ? Theme.accent : Theme.transparent
                        border.width: modelData.today && !modelData.selected
                            ? Theme.controlBorderWidth : 0

                        UiText {
                            anchors.centerIn: parent
                            text: String(parent.modelData.day)
                            color: parent.modelData.selected ? Theme.accentText
                                : parent.modelData.today ? Theme.textStrong
                                : parent.modelData.current ? Theme.menuText
                                : Theme.menuMutedText
                            font.bold: parent.modelData.selected || parent.modelData.today
                            opacity: parent.modelData.current ? 1 : 0.55
                        }

                        MouseArea {
                            id: dayMouse

                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: root.calendarModel.selectTimestamp(dayCell.modelData.timestamp)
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
