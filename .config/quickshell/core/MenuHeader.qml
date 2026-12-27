import QtQuick
import QtQuick.Layouts
import qs.core

RowLayout {
    id: root

    required property string title
    property bool showBack: false
    property real titleLetterSpacing: 1

    signal backRequested
    signal closeRequested

    implicitHeight: Theme.menuHeaderHeight
    spacing: Theme.spacingLg

    UiText {
        visible: root.showBack
        text: Icons.back + " Back"
        color: backMouse.containsMouse ? Theme.menuActionText : Theme.menuMutedText
        font.family: Theme.iconFontFamily
        font.pixelSize: Theme.fontBodySmallSize

        MouseArea {
            id: backMouse

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.backRequested()
        }
    }

    UiText {
        Layout.fillWidth: true
        text: root.title.toUpperCase()
        color: Theme.menuText
        font.letterSpacing: root.titleLetterSpacing
        font.bold: true
        elide: Text.ElideRight
    }

    UiText {
        text: Icons.close
        color: closeMouse.containsMouse ? Theme.menuActionText : Theme.menuMutedText
        font.family: Theme.iconFontFamily
        font.pixelSize: Theme.fontBodySmallSize

        MouseArea {
            id: closeMouse

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: root.closeRequested()
        }
    }
}
