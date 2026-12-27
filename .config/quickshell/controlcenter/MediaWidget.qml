import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.core

// MPRIS now-playing card used in the Control Center overview.
ColumnLayout {
    id: root

    readonly property var player: MediaModel.current
    readonly property bool hasPlayer: root.player !== null
    readonly property string title: root.hasPlayer
        ? MediaModel.trackTitle(root.player) : ""
    readonly property string artist: root.hasPlayer
        ? MediaModel.trackArtist(root.player) : ""
    readonly property string artUrl: root.hasPlayer
        ? String(root.player.trackArtUrl || "") : ""
    readonly property real trackLength: root.hasPlayer && root.player.lengthSupported
        ? Math.max(0, Number(root.player.length) || 0) : 0
    property real progressTick: 0
    property bool optimisticPlaying: false
    property bool optimisticActive: false
    readonly property real trackPosition: {
        root.progressTick;
        return root.hasPlayer ? Math.max(0, Number(root.player.position) || 0) : 0;
    }
    readonly property bool playing: root.optimisticActive ? root.optimisticPlaying
        : (root.hasPlayer && root.player.isPlaying === true)
    readonly property real progress: root.trackLength > 0
        ? Math.max(0, Math.min(1, root.trackPosition / root.trackLength)) : 0

    onPlayerChanged: root.clearOptimistic()
    onHasPlayerChanged: if (!root.hasPlayer) root.clearOptimistic()

    function clearOptimistic() {
        root.optimisticActive = false;
        optimisticTimer.stop();
    }

    function togglePlayback() {
        if (!root.hasPlayer || root.player.canTogglePlaying !== true) return;
        const next = !root.playing;
        root.optimisticPlaying = next;
        root.optimisticActive = true;
        optimisticTimer.restart();
        root.player.togglePlaying();
    }

    function formatTime(seconds) {
        const value = Math.max(0, Math.floor(Number(seconds) || 0));
        const minutes = Math.floor(value / 60);
        const remainder = value % 60;
        return minutes + ":" + (remainder < 10 ? "0" : "") + remainder;
    }

    function seekToRatio(ratio) {
        if (!root.hasPlayer || root.player.canSeek !== true
                || root.player.positionSupported !== true || root.trackLength <= 0)
            return;
        const clamped = Math.max(0, Math.min(1, ratio));
        root.player.position = clamped * root.trackLength;
        root.progressTick += 1;
    }

    Layout.fillWidth: true
    spacing: Theme.spacingSm

    RowLayout {
        Layout.fillWidth: true
        spacing: Theme.spacingMd

        Rectangle {
            Layout.preferredWidth: Theme.scaledSize(54)
            Layout.preferredHeight: Theme.scaledSize(54)
            radius: Theme.smallRadius
            color: Theme.bg
            border.color: Theme.border
            border.width: Theme.controlBorderWidth
            clip: true

            Image {
                id: coverArt

                anchors.fill: parent
                anchors.margins: Theme.scaledSize(2)
                source: root.artUrl
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                cache: true
                visible: status === Image.Ready
            }

            IconText {
                anchors.centerIn: parent
                visible: !coverArt.visible
                text: Icons.music
                color: Theme.placeholder
                font.pixelSize: Theme.scaledSize(22)
            }
        }

        ColumnLayout {
            Layout.fillWidth: true
            spacing: 2

            Text {
                Layout.fillWidth: true
                text: root.title
                color: Theme.popupText
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontBodySmallSize
                font.bold: true
                elide: Text.ElideRight
            }

            Text {
                Layout.fillWidth: true
                text: root.artist
                color: Theme.textMuted
                font.family: Theme.fontFamily
                font.pixelSize: Theme.fontCaptionSize
                elide: Text.ElideRight
            }

            RowLayout {
                Layout.fillWidth: true
                spacing: Theme.spacingXs

                ShellButton {
                    label: ""
                    leadingLabel: Icons.previous
                    accessibleDescription: "Previous track"
                    enabled: root.hasPlayer && root.player.canGoPrevious === true
                    onActivated: root.player.previous()
                }

                ShellButton {
                    label: ""
                    leadingLabel: root.playing ? Icons.pause : Icons.play
                    accessibleDescription: root.playing ? "Pause" : "Play"
                    primary: true
                    enabled: root.hasPlayer && root.player.canTogglePlaying === true
                    onActivated: root.togglePlayback()
                }

                ShellButton {
                    label: ""
                    leadingLabel: Icons.next
                    accessibleDescription: "Next track"
                    enabled: root.hasPlayer && root.player.canGoNext === true
                    onActivated: root.player.next()
                }

                ShellButton {
                    visible: MediaModel.playerCount > 1
                    label: (MediaModel.currentIndex + 1) + "/" + MediaModel.playerCount
                    leadingLabel: Icons.switchPlayer
                    accessibleDescription: "Switch media player"
                    onActivated: MediaModel.cycle(1, false)
                }
            }
        }
    }

    RowLayout {
        Layout.fillWidth: true
        visible: root.trackLength > 0
        spacing: Theme.spacingSm

        Text {
            text: root.formatTime(root.trackPosition)
            color: Theme.textMuted
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontCaptionSize
        }

        Item {
            Layout.fillWidth: true
            Layout.preferredHeight: Theme.scaledSize(16)

            Rectangle {
                id: progressTrack

                anchors.left: parent.left
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                height: Theme.scaledSize(4)
                radius: height / 2
                color: Theme.controlNormalFill
                border.color: Theme.controlNormalBorder
                border.width: Theme.controlBorderWidth

                Rectangle {
                    anchors.left: parent.left
                    anchors.verticalCenter: parent.verticalCenter
                    width: Math.round(parent.width * root.progress)
                    height: parent.height
                    radius: parent.radius
                    color: Theme.accent
                }
            }

            MouseArea {
                anchors.fill: parent
                enabled: root.hasPlayer && root.player.canSeek === true
                    && root.player.positionSupported === true
                hoverEnabled: true
                cursorShape: enabled ? Qt.PointingHandCursor : Qt.ArrowCursor

                function ratioAt(x) {
                    return Math.max(0, Math.min(1, x / Math.max(1, width)));
                }

                onPressed: function(mouse) {
                    root.seekToRatio(ratioAt(mouse.x));
                }
                onPositionChanged: function(mouse) {
                    if (pressed) root.seekToRatio(ratioAt(mouse.x));
                }
            }
        }

        Text {
            text: root.formatTime(root.trackLength)
            color: Theme.textMuted
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontCaptionSize
        }
    }

    Timer {
        id: optimisticTimer

        interval: 2500
        repeat: false
        onTriggered: root.clearOptimistic()
    }

    Connections {
        target: root.player

        function onIsPlayingChanged() {
            if (!root.optimisticActive || !root.hasPlayer) return;
            if ((root.player.isPlaying === true) === root.optimisticPlaying)
                root.clearOptimistic();
        }
    }

    Timer {
        interval: 500
        running: root.playing && root.trackLength > 0
        repeat: true
        onTriggered: root.progressTick += 1
    }
}
