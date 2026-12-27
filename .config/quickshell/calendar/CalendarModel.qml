import QtQuick
import Quickshell

Scope {
    id: root

    property bool visible: false
    property double timestamp: Date.now()
    property int year: new Date(root.timestamp).getFullYear()
    property int month: new Date(root.timestamp).getMonth()

    readonly property string monthTitle: Qt.formatDate(
        new Date(root.year, root.month, 1), "MMMM yyyy")

    readonly property var days: {
        const first = new Date(root.year, root.month, 1);
        const offset = (first.getDay() + 6) % 7;
        const today = new Date(root.timestamp);
        const rows = [];
        for (let index = 0; index < 42; index++) {
            const date = new Date(root.year, root.month, index - offset + 1);
            rows.push({
                day: date.getDate(),
                current: date.getMonth() === root.month && date.getFullYear() === root.year,
                today: date.toDateString() === today.toDateString()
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
        root.year = now.getFullYear();
        root.month = now.getMonth();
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
