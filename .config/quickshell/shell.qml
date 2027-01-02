//@ pragma UseQApplication

import QtQuick
import Quickshell
import Quickshell.Io
import qs.core
import qs.calendar
import qs.controlcenter
import qs.notifications
import qs.tray

pragma ComponentBehavior: Bound

ShellRoot {
    id: root

    // Invisible top-left anchor used by every PopupWindow in the shell.
    // Keep it zero-sized and ignored so i3 does not reserve a 1px dock strip.
    PanelWindow {
        id: anchorWindow

        anchors {
            top: true
            left: true
        }

        implicitWidth: 0
        implicitHeight: 0
        exclusionMode: ExclusionMode.Ignore
        focusable: false
        color: Theme.transparent
    }

    NotificationModel {
        id: notificationModel
    }

    ControlCenterModel {
        id: controlCenterModel
    }

    CalendarModel {
        id: calendarModel
    }

    ControlCenterWindow {
        id: controlCenterWindow

        targetWindow: anchorWindow
        controlCenterModel: controlCenterModel
        notificationModel: notificationModel
    }

    NotificationPopupWindow {
        id: notificationPopup

        targetWindow: anchorWindow
        notificationModel: notificationModel
    }

    NotificationHistoryWindow {
        id: notificationHistory

        targetWindow: anchorWindow
        notificationModel: notificationModel
    }

    CalendarWindow {
        id: calendarWindow

        targetWindow: anchorWindow
        calendarModel: calendarModel
    }

    TrayPanel {
        id: trayPanel

        targetWindow: anchorWindow
    }

    Connections {
        target: controlCenterModel

        function onVisibleChanged() {
            if (controlCenterModel.visible) {
                notificationModel.closeHistory();
                calendarModel.close();
            }
        }
    }

    Connections {
        target: notificationModel

        function onHistoryVisibleChanged() {
            if (notificationModel.historyVisible) {
                controlCenterModel.close();
                calendarModel.close();
            }
        }

        function onEscapeRequested() {
            notificationModel.closeHistory();
            controlCenterModel.open();
        }
    }

    IpcHandler {
        target: "controlcenter"

        function open(): void {
            controlCenterModel.open();
        }

        function close(): void {
            controlCenterModel.close();
        }

        function toggle(): void {
            controlCenterModel.toggle();
        }

        function back(): void {
            controlCenterModel.goBack();
        }

        function openPage(page: string): void {
            if (page === "notifications") {
                controlCenterModel.close();
                notificationModel.openHistory();
            } else {
                controlCenterModel.openPage(page);
            }
        }

        function togglePage(page: string): void {
            if (page === "notifications") {
                if (notificationModel.historyVisible) {
                    notificationModel.closeHistory();
                } else {
                    controlCenterModel.close();
                    notificationModel.openHistory();
                }
            } else {
                controlCenterModel.togglePage(page);
            }
        }

        function visible(): bool {
            return controlCenterModel.visible;
        }
    }

    IpcHandler {
        target: "notifications"

        function openHistory(): void {
            notificationModel.openHistory();
        }

        function closeHistory(): void {
            notificationModel.closeHistory();
        }

        function back(): void {
            notificationModel.goBack();
        }

        function toggleHistory(): void {
            notificationModel.toggleHistory();
        }

        function clearHistory(): void {
            notificationModel.clearHistory();
        }

        function toggleDnd(): void {
            notificationModel.setDoNotDisturb(!notificationModel.doNotDisturb);
        }

        function dnd(): bool {
            return notificationModel.doNotDisturb;
        }
    }

    Connections {
        target: calendarModel

        function onVisibleChanged() {
            if (calendarModel.visible) {
                controlCenterModel.close();
                notificationModel.closeHistory();
            }
        }
    }

    IpcHandler {
        target: "calendar"

        function open(): void {
            calendarModel.open();
        }

        function close(): void {
            calendarModel.close();
        }

        function toggle(): void {
            calendarModel.toggle();
        }

        function previousMonth(): void {
            calendarModel.changeMonth(-1);
        }

        function nextMonth(): void {
            calendarModel.changeMonth(1);
        }

        function today(): void {
            calendarModel.today();
        }

        function visible(): bool {
            return calendarModel.visible;
        }
    }

    IpcHandler {
        target: "tray"

        function toggle(): void {
            trayPanel.shown = !trayPanel.shown;
        }

        function show(): void {
            trayPanel.shown = true;
        }

        function hide(): void {
            trayPanel.shown = false;
        }

        function visible(): bool {
            return trayPanel.shown;
        }
    }

    IpcHandler {
        target: "media"

        function next(): void {
            MediaModel.cycle(1);
        }

        function previous(): void {
            MediaModel.cycle(-1);
        }

        function select(key: string): void {
            MediaModel.selectByKey(key);
        }

        function current(): string {
            const player = MediaModel.current;
            return player ? MediaModel.trackTitle(player) + " | "
                + MediaModel.playerName(player) : "";
        }
    }
}
