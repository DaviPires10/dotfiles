import QtQuick
import Quickshell

Scope {
    id: root

    property bool visible: false
    property double timestamp: Date.now()
    property double selectedTimestamp: Date.now()
    property int year: new Date(root.timestamp).getFullYear()
    property int month: new Date(root.timestamp).getMonth()

    readonly property string monthTitle: Qt.formatDate(
        new Date(root.year, root.month, 1), "MMMM yyyy")
    readonly property string selectedDateKey: Qt.formatDate(
        new Date(root.selectedTimestamp), "yyyy-MM-dd")
    readonly property string todayDateKey: Qt.formatDate(
        new Date(root.timestamp), "yyyy-MM-dd")

    readonly property var days: {
        const first = new Date(root.year, root.month, 1);
        const offset = (first.getDay() + 6) % 7;
        const rows = [];
        for (let index = 0; index < 42; index++) {
            const date = new Date(root.year, root.month, index - offset + 1);
            const dateKey = Qt.formatDate(date, "yyyy-MM-dd");
            rows.push({
                day: date.getDate(),
                timestamp: date.getTime(),
                current: date.getMonth() === root.month && date.getFullYear() === root.year,
                today: dateKey === root.todayDateKey,
                selected: dateKey === root.selectedDateKey
            });
        }
        return rows;
    }

    Timer {
        interval: 60000
        repeat: true
        running: root.visible
        onTriggered: root.timestamp = Date.now()
    }

    function today() {
        const now = new Date();
        root.timestamp = now.getTime();
        root.selectedTimestamp = now.getTime();
        root.year = now.getFullYear();
        root.month = now.getMonth();
    }

    function selectTimestamp(timestamp) {
        const date = new Date(timestamp);
        root.selectedTimestamp = date.getTime();
        root.year = date.getFullYear();
        root.month = date.getMonth();
    }

    function changeMonth(delta) {
        const date = new Date(root.year, root.month + delta, 1);
        root.year = date.getFullYear();
        root.month = date.getMonth();
    }

    function open() {
        root.today();
        root.visible = true;
    }

    function toggle() {
        if (root.visible) {
            root.close();
            return;
        }
        root.open();
    }

    function close() {
        root.visible = false;
    }
}
