import QtQuick
import QtQuick.Layouts
import qs.core

Rectangle {
    id: root

    required property string label
    property string detail: ""
    property string leadingLabel: ""
    property bool active: false
    property bool navigates: false

    signal activated

    implicitHeight: Theme.controlRowHeight
    radius: Theme.controlRadius
    color: root.active ? Theme.menuSelectedBackground
        : rowMouse.containsMouse ? Theme.menuHoverBackground : Theme.transparent

    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: Theme.controlPaddingX
        anchors.rightMargin: Theme.controlPaddingX
        spacing: Theme.spacingLg

        IconText {
            visible: root.leadingLabel.length > 0
            Layout.preferredWidth: visible ? Theme.scaledSize(18) : 0
            Layout.alignment: Qt.AlignVCenter
            text: root.leadingLabel
            color: root.active ? Theme.menuSelectedText
                : rowMouse.containsMouse ? Theme.menuHoverText : Theme.menuActionText
            font.pixelSize: Theme.fontBodySmallSize
        }

        UiText {
            Layout.fillWidth: true
            text: root.label
            color: root.active ? Theme.menuSelectedText
                : rowMouse.containsMouse ? Theme.menuHoverText : Theme.menuText
            elide: Text.ElideRight
        }

        UiText {
            id: rowDetail

            Layout.alignment: Qt.AlignVCenter
            text: root.detail.length > 0
                ? root.detail : root.navigates ? Icons.chevronRight : ""
            font.family: root.detail.length === 0 && root.navigates
                ? Theme.iconFontFamily : Theme.fontFamily
            color: root.active ? Theme.menuSelectedText
                : rowMouse.containsMouse ? Theme.menuHoverText : Theme.menuMutedText
        }
    }

    MouseArea {
        id: rowMouse

        anchors.fill: parent
        enabled: root.enabled
        hoverEnabled: true
        cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor
        onClicked: root.activated()
    }
}
