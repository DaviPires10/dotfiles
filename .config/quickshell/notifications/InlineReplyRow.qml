import QtQuick
import QtQuick.Layouts
import qs.core

// Compact reply box shared by notification popups and history cards.
Rectangle {
    id: root

    property string placeholder: "Reply..."
    readonly property bool active: replyInput.activeFocus || replyInput.text.length > 0

    signal submitted(string text)
    signal focusRequested

    function submit() {
        const value = replyInput.text.trim();
        if (value.length === 0) return;
        replyInput.text = "";
        replyInput.focus = false;
        root.submitted(value);
    }

    Layout.fillWidth: true
    implicitHeight: Theme.scaledSize(38)
    radius: Theme.smallRadius
    color: Theme.bg
    border.color: replyInput.activeFocus ? Theme.accent : Theme.controlNormalBorder
    border.width: Theme.controlBorderWidth

    RowLayout {
        anchors.fill: parent
        anchors.margins: Theme.spacingXs
        spacing: Theme.spacingXs

        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true

            TextInput {
                id: replyInput

                anchors.fill: parent
                anchors.leftMargin: Theme.spacingSm
                anchors.rightMargin: Theme.spacingSm
                color: Theme.text
                selectionColor: Theme.accent
                selectedTextColor: Theme.accentText
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontBodySmallSize
                verticalAlignment: TextInput.AlignVCenter
                selectByMouse: true
                clip: true
                onActiveFocusChanged: if (activeFocus) root.focusRequested()
                onAccepted: root.submit()
            }

            Text {
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.leftMargin: Theme.spacingSm
                anchors.rightMargin: Theme.spacingSm
                anchors.verticalCenter: parent.verticalCenter
                visible: replyInput.text.length === 0
                text: root.placeholder
                color: Theme.placeholder
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontBodySmallSize
                elide: Text.ElideRight
            }
        }

        ShellButton {
            label: "Send"
            compact: true
            enabled: replyInput.text.trim().length > 0
            onActivated: root.submit()
        }
    }
}
