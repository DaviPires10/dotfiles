import QtQuick
import qs.core

Item {
    id: root

    property Flickable flickable: null
    readonly property bool needed: root.flickable !== null
        && root.flickable.contentHeight > root.flickable.height + 1

    visible: root.needed
    width: Theme.scaledSize(6)
    z: 20

    Rectangle {
        anchors.fill: parent
        radius: width / 2
        color: Theme.controlNormalFill
        border.color: Theme.controlNormalBorder
        border.width: 1
    }

    Rectangle {
        id: thumb

        width: parent.width
        height: Math.max(Theme.scaledSize(28),
            root.height * root.flickable.height / Math.max(root.flickable.contentHeight, 1))
        radius: width / 2
        color: Theme.accent
        y: {
            if (!root.flickable) return 0;
            const span = Math.max(1, root.flickable.contentHeight - root.flickable.height);
            const travel = Math.max(0, root.height - height);
            return Math.max(0, Math.min(travel,
                travel * root.flickable.contentY / span));
        }
    }

    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.LeftButton
        onPressed: mouse => root.scrollTo(mouse.y)
        onPositionChanged: mouse => {
            if (pressed) root.scrollTo(mouse.y);
        }
    }

    function scrollTo(y) {
        if (!root.flickable) return;
        const travel = Math.max(1, root.height - thumb.height);
        const fraction = Math.max(0, Math.min(1, (y - thumb.height / 2) / travel));
        const span = Math.max(0, root.flickable.contentHeight - root.flickable.height);
        root.flickable.contentY = Math.max(0, Math.min(span, fraction * span));
    }
}
