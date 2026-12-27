import QtQuick
import qs.core

Rectangle {
    id: root

    property string imageSource: ""
    property string iconSource: ""

    readonly property string primarySource: imageSource.length > 0 ? imageSource : iconSource
    readonly property string fallbackSource: imageSource.length > 0 ? iconSource : ""
    readonly property bool usingNotificationImage: imageSource.length > 0

    visible: primarySource.length > 0
    implicitWidth: Theme.notificationAvatarSize
    implicitHeight: Theme.notificationAvatarSize
    radius: Theme.smallRadius
    color: Theme.controlNormalFill
    border.color: Theme.controlNormalBorder
    border.width: Theme.controlBorderWidth
    clip: true

    Image {
        id: primaryImage

        anchors.fill: parent
        anchors.margins: root.usingNotificationImage ? 0 : Theme.scaledSize(5)
        source: root.primarySource
        fillMode: root.usingNotificationImage ? Image.PreserveAspectCrop : Image.PreserveAspectFit
        asynchronous: true
        smooth: true
        cache: true
        visible: status === Image.Ready
    }

    Image {
        anchors.fill: parent
        anchors.margins: Theme.scaledSize(5)
        source: root.fallbackSource
        fillMode: Image.PreserveAspectFit
        asynchronous: true
        smooth: true
        cache: true
        visible: !primaryImage.visible && status === Image.Ready
    }
}
