import QtQuick
import QtQuick.Layouts
import qs.core

pragma ComponentBehavior: Bound

ClickAwayPopup {
    id: root

    required property var controlCenterModel
    required property var notificationModel

    readonly property int compactRowHeight: Math.max(28, Theme.fontBodySize + 12)
    readonly property int maximumHeight: root.targetScreen
        ? Math.max(240, root.targetScreen.height - Theme.panelHeight - 4) : 240

    property string passwordSsid: ""
    property string passwordText: ""
    property string passwordMode: "connect"
    property string networkMenuSsid: ""
    property string bluetoothMenuMac: ""
    property string armedAction: ""

    visible: root.controlCenterModel.visible
    escapeTarget: "controlcenter"
    escapeMethod: "back"
    popupWidth: Theme.controlCenterWidth
    popupX: root.targetScreen
        ? Math.max(0, root.targetScreen.width - Theme.controlCenterWidth - Theme.controlCenterX)
        : Theme.controlCenterX
    popupY: Theme.panelHeight + 2
    popupHeight: root.maximumHeight
    onDismissed: root.controlCenterModel.close()

    onVisibleChanged: {
        if (visible) {
            root.passwordSsid = "";
            root.passwordText = "";
            root.passwordMode = "connect";
            root.networkMenuSsid = "";
            root.bluetoothMenuMac = "";
            root.armedAction = "";
            Qt.callLater(function() { controlCard.forceActiveFocus(); });
        }
    }

    Connections {
        target: root.controlCenterModel

        function onPageChanged() {
            root.passwordSsid = "";
            root.passwordText = "";
            root.passwordMode = "connect";
            root.networkMenuSsid = "";
            root.bluetoothMenuMac = "";
            root.armedAction = "";
            menuFlick.contentY = 0;
            Qt.callLater(function() { controlCard.forceActiveFocus(); });
        }
    }

    Timer {
        id: armTimer
        interval: 4000
        repeat: false
        onTriggered: root.armedAction = ""
    }

    function pageTitle() {
        switch (root.controlCenterModel.page) {
        case "network": return "Network";
        case "bluetooth": return "Bluetooth";
        case "audio": return "Audio";
        case "session": return "Session";
        case "actions": return "Quick Actions";
        default: return "Control Center";
        }
    }

    function connectedDeviceName() {
        for (const device of root.controlCenterModel.btDevices) {
            if (device.connected) return device.name;
        }
        return "On";
    }

    function bluetoothDetail() {
        if (!root.controlCenterModel.bluetoothPowered) return "Off";
        if (root.controlCenterModel.bluetoothSearching) return "Searching...";
        return root.connectedDeviceName();
    }

    function wifiDetail() {
        if (!root.controlCenterModel.wifiEnabled) return "Off";
        if (root.controlCenterModel.wifiSsid.length > 0)
            return root.controlCenterModel.wifiSsid;
        if (root.controlCenterModel.wifiSearching) return "Searching...";
        return "Not connected";
    }

    function powerProfileLabel(profile) {
        switch (profile) {
        case "performance": return "Performance";
        case "power-saver": return "Power Saver";
        default: return "Balanced";
        }
    }

    function powerProfileIcon(profile) {
        switch (profile) {
        case "performance": return Icons.performance;
        case "power-saver": return Icons.powerSaver;
        default: return Icons.balanced;
        }
    }

    function requestNetwork(network) {
        if (root.controlCenterModel.busy) return;
        root.networkMenuSsid = "";
        root.passwordMode = "connect";
        if (network.security.length > 0 && !network.saved) {
            root.passwordText = "";
            root.passwordSsid = "";
            Qt.callLater(function() { root.passwordSsid = network.ssid; });
        } else {
            root.passwordSsid = "";
            root.passwordText = "";
            root.controlCenterModel.connectWifi(network.ssid, "");
        }
    }

    function toggleNetworkMenu(ssid) {
        root.networkMenuSsid = root.networkMenuSsid === ssid ? "" : ssid;
    }

    function toggleBluetoothMenu(mac) {
        root.bluetoothMenuMac = root.bluetoothMenuMac === mac ? "" : mac;
    }

    function bluetoothHasMenu(device) {
        return device.paired || device.connected;
    }

    function bluetoothIcon(device) {
        switch (device.kind) {
        case "tv": return Icons.bluetoothTv;
        case "controller": return Icons.bluetoothController;
        case "headphones": return Icons.bluetoothHeadphones;
        case "speaker": return Icons.bluetoothSpeaker;
        case "mouse": return Icons.bluetoothMouse;
        case "keyboard": return Icons.bluetoothKeyboard;
        case "phone": return Icons.bluetoothPhone;
        case "computer": return Icons.bluetoothComputer;
        case "watch": return Icons.bluetoothWatch;
        case "printer": return Icons.bluetoothPrinter;
        case "camera": return Icons.bluetoothCamera;
        case "tablet": return Icons.bluetoothTablet;
        case "remote": return Icons.bluetoothRemote;
        case "network": return Icons.bluetoothNetwork;
        default: return Icons.bluetooth;
        }
    }

    function forgetBluetooth(device) {
        if (root.controlCenterModel.busy) return;
        root.bluetoothMenuMac = "";
        root.controlCenterModel.btForget(device.mac);
    }

    function networkHasMenu(network) {
        return network.saved || (network.security.length > 0 && network.inUse);
    }

    function openPasswordPrompt(ssid, mode) {
        root.networkMenuSsid = "";
        root.passwordSsid = "";
        root.passwordText = "";
        root.passwordMode = mode;
        Qt.callLater(function() { root.passwordSsid = ssid; });
    }

    function clearPasswordPrompt() {
        root.passwordSsid = "";
        root.passwordText = "";
        root.passwordMode = "connect";
    }

    function forgetNetwork(network) {
        if (root.controlCenterModel.busy) return;
        root.networkMenuSsid = "";
        if (root.passwordSsid === network.ssid) root.clearPasswordPrompt();
        root.controlCenterModel.forgetWifi(network.ssid);
    }

    function submitPassword(ssid) {
        if (root.controlCenterModel.busy || root.passwordText.length === 0) return;
        const password = root.passwordText;
        const mode = root.passwordMode;
        root.clearPasswordPrompt();
        if (mode === "change") root.controlCenterModel.changeWifiPassword(ssid, password);
        else root.controlCenterModel.connectWifi(ssid, password);
    }

    function launchPicker(id) {
        root.controlCenterModel.close();
        Qt.callLater(function() { root.controlCenterModel.runQuickAction(id); });
    }

    function runSession(action) {
        if (action === "lock" || action === "suspend" || action === "hibernate") {
            root.armedAction = "";
            root.controlCenterModel.sessionAction(action);
            return;
        }
        if (root.armedAction === action) {
            root.armedAction = "";
            root.controlCenterModel.sessionAction(action);
            return;
        }
        root.armedAction = action;
        armTimer.restart();
    }

    function sessionLabel(action, normal, confirm) {
        return root.armedAction === action ? confirm : normal;
    }

    function securityLabel(security) {
        if (!security || security.length === 0) return "Open";
        return security.replace("WPA1 WPA2", "WPA2");
    }

    component MenuActionItem: Rectangle {
        id: menuItem

        property string label: ""
        property string icon: ""
        property bool danger: false

        signal activated

        Layout.fillWidth: true
        implicitHeight: 30
        radius: Theme.controlRadius
        color: menuItemMouse.containsMouse ? Theme.menuHoverBackground : Theme.transparent

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: Theme.controlPaddingX
            anchors.rightMargin: Theme.controlPaddingX
            spacing: Theme.spacingLg

            IconText {
                Layout.preferredWidth: Theme.scaledSize(16)
                Layout.alignment: Qt.AlignVCenter
                text: menuItem.icon
                color: menuItem.danger ? Theme.danger
                    : menuItemMouse.containsMouse ? Theme.menuHoverText : Theme.menuActionText
                font.pixelSize: Theme.fontBodySmallSize
            }

            UiText {
                Layout.fillWidth: true
                text: menuItem.label
                color: menuItem.danger ? Theme.danger
                    : menuItemMouse.containsMouse ? Theme.menuHoverText : Theme.menuText
                font.pixelSize: Theme.fontBodySmallSize
                elide: Text.ElideRight
            }
        }

        MouseArea {
            id: menuItemMouse

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: menuItem.activated()
        }
    }

    component QuickTile: Rectangle {
        id: tile

        property string label: ""
        property string detail: ""
        property string icon: ""
        property bool active: false

        signal activated
        signal rightClicked

        Layout.fillWidth: true
        implicitHeight: 54
        radius: Theme.smallRadius
        activeFocusOnTab: true
        color: tile.active ? Theme.controlSelectedFill
            : tileMouse.containsMouse ? Theme.controlHoverFill : Theme.controlNormalFill
        border.color: tile.active ? Theme.controlSelectedBorder
            : tileMouse.containsMouse ? Theme.controlHoverBorder : Theme.controlNormalBorder
        border.width: Theme.controlBorderWidth

        Keys.onPressed: event => {
            if (!event.isAutoRepeat
                    && (event.key === Qt.Key_Return || event.key === Qt.Key_Enter || event.key === Qt.Key_Space)) {
                tile.activated();
                event.accepted = true;
            }
        }

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 10
            spacing: 8

            IconText {
                Layout.preferredWidth: Theme.scaledSize(18)
                Layout.alignment: Qt.AlignVCenter
                text: tile.icon
                color: tile.active ? Theme.textStrong : Theme.placeholder
                font.pixelSize: Theme.scaledSize(16)
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                Text {
                    Layout.fillWidth: true
                    text: tile.label
                    color: tile.active ? Theme.menuSelectedText : Theme.text
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontBodySmallSize
                    font.bold: true
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    text: tile.detail
                    color: tile.active ? Theme.text : Theme.textMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontCaptionSize
                    elide: Text.ElideRight
                }
            }
        }

        MouseArea {
            id: tileMouse

            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            acceptedButtons: Qt.LeftButton | Qt.RightButton
            onClicked: event => {
                tile.forceActiveFocus();
                if (event.button === Qt.RightButton) tile.rightClicked();
                else tile.activated();
            }
        }
    }

    component GroupCard: Rectangle {
        id: card

        default property alias content: cardColumn.data

        Layout.fillWidth: true
        implicitHeight: cardColumn.implicitHeight + 10
        color: Theme.controlNormalFill
        border.color: Theme.controlNormalBorder
        border.width: Theme.controlBorderWidth
        radius: Theme.smallRadius

        ColumnLayout {
            id: cardColumn

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 5
            spacing: 2
        }
    }

    component ToggleRow: Rectangle {
        id: toggleRow

        property string label: ""
        property string detail: ""
        property string leadingLabel: ""
        property bool checked: false
        property bool toggleBusy: false

        signal toggled

        Layout.fillWidth: true
        implicitHeight: 40
        radius: Theme.smallRadius
        color: Theme.controlNormalFill
        border.color: Theme.controlNormalBorder
        border.width: Theme.controlBorderWidth

        RowLayout {
            anchors.fill: parent
            anchors.leftMargin: 10
            anchors.rightMargin: 8
            spacing: 8

            IconText {
                visible: toggleRow.leadingLabel.length > 0
                Layout.preferredWidth: visible ? Theme.scaledSize(18) : 0
                Layout.alignment: Qt.AlignVCenter
                text: toggleRow.leadingLabel
                color: toggleRow.checked ? Theme.textStrong : Theme.textMuted
                font.pixelSize: Theme.fontBodySize
            }

            ColumnLayout {
                Layout.fillWidth: true
                spacing: 0

                Text {
                    Layout.fillWidth: true
                    text: toggleRow.label
                    color: toggleRow.checked ? Theme.textStrong : Theme.text
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontBodySize
                    font.bold: true
                    elide: Text.ElideRight
                }

                Text {
                    Layout.fillWidth: true
                    visible: toggleRow.detail.length > 0
                    text: toggleRow.detail
                    color: toggleRow.checked ? Theme.text : Theme.textMuted
                    font.family: Theme.fontFamily
                    font.pixelSize: Theme.fontCaptionSize
                    elide: Text.ElideRight
                }
            }

            PanelToggleSwitch {
                checked: toggleRow.checked
                busy: toggleRow.toggleBusy
                accessibleName: toggleRow.label
                onToggled: toggleRow.toggled()
            }
        }
    }

    ShellSurface {
        id: controlCard

        anchors.fill: parent
        implicitHeight: contentColumn.implicitHeight + margin * 2
        margin: Theme.spacingLg
        focus: true

        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape) {
                root.controlCenterModel.goBack();
                event.accepted = true;
            }
        }

        Flickable {
            id: menuFlick

            anchors.fill: parent
            anchors.rightMargin: Theme.scaledSize(10)
            contentWidth: width
            contentHeight: contentColumn.implicitHeight
            clip: true
            boundsBehavior: Flickable.StopAtBounds
            flickableDirection: Flickable.VerticalFlick

            ColumnLayout {
                id: contentColumn

                width: menuFlick.width
                spacing: Theme.spacingSm

                MenuHeader {
                    Layout.fillWidth: true
                    title: root.pageTitle()
                    showBack: root.controlCenterModel.page !== "overview"
                    titleLetterSpacing: root.controlCenterModel.page === "overview" ? 2 : 1
                    onBackRequested: root.controlCenterModel.setPage("overview")
                    onCloseRequested: root.controlCenterModel.close()
                }

                Rectangle {
                    Layout.fillWidth: true
                    visible: root.controlCenterModel.message.length > 0
                    implicitHeight: messageText.implicitHeight + 12
                    radius: Theme.smallRadius
                    color: root.controlCenterModel.messageIsError
                        ? Theme.dangerSurface : Theme.controlSelectedFill
                    border.color: root.controlCenterModel.messageIsError
                        ? Theme.danger : Theme.controlNormalBorder
                    border.width: Theme.controlBorderWidth

                    IconText {
                        id: messageIcon

                        anchors.left: parent.left
                        anchors.leftMargin: 9
                        anchors.verticalCenter: parent.verticalCenter
                        text: Icons.error
                        color: Theme.danger
                        font.pixelSize: Theme.fontBodySmallSize
                    }

                    UiText {
                        id: messageText

                        anchors.left: messageIcon.right
                        anchors.leftMargin: 6
                        anchors.right: parent.right
                        anchors.verticalCenter: parent.verticalCenter
                        anchors.rightMargin: 9
                        text: root.controlCenterModel.message
                        color: root.controlCenterModel.messageIsError ? Theme.danger : Theme.text
                        font.pixelSize: Theme.fontBodySmallSize
                        wrapMode: Text.Wrap
                    }
                }

                PanelSeparator {}

                // ---------------- Overview ----------------
                ColumnLayout {
                    Layout.fillWidth: true
                    visible: root.controlCenterModel.page === "overview"
                    spacing: Theme.spacingSm

                    GridLayout {
                        Layout.fillWidth: true
                        columns: 2
                        columnSpacing: Theme.spacingSm
                        rowSpacing: Theme.spacingSm

                        QuickTile {
                            label: "Wi-Fi"
                            icon: Icons.wifi
                            active: root.controlCenterModel.wifiEnabled
                            detail: root.wifiDetail()
                            onActivated: root.controlCenterModel.toggleWifi()
                            onRightClicked: root.controlCenterModel.setPage("network")
                        }

                        QuickTile {
                            label: "Bluetooth"
                            icon: Icons.bluetooth
                            active: root.controlCenterModel.bluetoothPowered
                            detail: root.bluetoothDetail()
                            onActivated: root.controlCenterModel.toggleBluetooth()
                            onRightClicked: root.controlCenterModel.setPage("bluetooth")
                        }

                        QuickTile {
                            label: "Airplane Mode"
                            icon: Icons.airplane
                            active: root.controlCenterModel.airplaneMode
                            detail: root.controlCenterModel.airplaneMode ? "On" : "Off"
                            onActivated: root.controlCenterModel.toggleAirplane()
                        }

                        QuickTile {
                            label: "Do Not Disturb"
                            icon: Icons.doNotDisturb
                            active: root.notificationModel.doNotDisturb
                            detail: root.notificationModel.initialLoading
                                ? "Loading..." : (root.notificationModel.doNotDisturb ? "On" : "Off")
                            onActivated: root.notificationModel.setDoNotDisturb(!root.notificationModel.doNotDisturb)
                        }
                    }

                    SectionLabel {
                        label: "Now Playing"
                        Layout.topMargin: 2
                        visible: mediaWidget.hasPlayer
                    }

                    GroupCard {
                        visible: mediaWidget.hasPlayer

                        MediaWidget {
                            id: mediaWidget

                            Layout.fillWidth: true
                        }
                    }

                    SectionLabel {
                        label: "Levels"
                        Layout.topMargin: 2
                    }

                    GroupCard {
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.leftMargin: 6
                            Layout.rightMargin: 6

                            IconText {
                                Layout.alignment: Qt.AlignVCenter
                                Layout.rightMargin: Theme.spacingSm
                                text: Icons.volume
                                color: Theme.accent
                                font.pixelSize: Theme.fontBodySmallSize
                            }

                            UiText {
                                Layout.fillWidth: true
                                text: "Output Volume"
                                font.pixelSize: Theme.fontBodySmallSize
                                font.bold: true
                            }

                            UiText {
                                text: root.controlCenterModel.volumeMuted
                                    ? "Muted" : root.controlCenterModel.volume + "%"
                                color: Theme.textMuted
                                font.pixelSize: Theme.fontBodySmallSize
                            }

                            ShellButton {
                                label: root.controlCenterModel.volumeMuted ? "Unmute" : "Mute"
                                leadingLabel: root.controlCenterModel.volumeMuted ? Icons.volumeMuted : Icons.volume
                                enabled: !root.controlCenterModel.busy
                                onActivated: root.controlCenterModel.toggleVolumeMute()
                            }
                        }

                        PanelSlider {
                            Layout.fillWidth: true
                            Layout.leftMargin: 6
                            Layout.rightMargin: 6
                            value: root.controlCenterModel.volume
                            minimum: 0
                            maximum: 100
                            step: 5
                            muted: root.controlCenterModel.volumeMuted
                            enabled: !root.controlCenterModel.busy
                            onValueCommitted: value => root.controlCenterModel.setVolume(value)
                        }

                        PanelSeparator {
                            Layout.topMargin: 2
                            Layout.bottomMargin: 2
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.leftMargin: 6
                            Layout.rightMargin: 6

                            IconText {
                                Layout.alignment: Qt.AlignVCenter
                                Layout.rightMargin: Theme.spacingSm
                                text: Icons.microphone
                                color: Theme.accent
                                font.pixelSize: Theme.fontBodySmallSize
                            }

                            UiText {
                                Layout.fillWidth: true
                                text: "Microphone"
                                font.pixelSize: Theme.fontBodySmallSize
                                font.bold: true
                            }

                            UiText {
                                text: root.controlCenterModel.micMuted
                                    ? "Muted" : root.controlCenterModel.micVolume + "%"
                                color: Theme.textMuted
                                font.pixelSize: Theme.fontBodySmallSize
                            }

                            ShellButton {
                                label: root.controlCenterModel.micMuted ? "Unmute" : "Mute"
                                leadingLabel: root.controlCenterModel.micMuted ? Icons.microphoneMuted : Icons.microphone
                                enabled: !root.controlCenterModel.busy
                                onActivated: root.controlCenterModel.toggleMicMute()
                            }
                        }

                        PanelSlider {
                            Layout.fillWidth: true
                            Layout.leftMargin: 6
                            Layout.rightMargin: 6
                            value: root.controlCenterModel.micVolume
                            minimum: 0
                            maximum: 100
                            step: 5
                            muted: root.controlCenterModel.micMuted
                            enabled: !root.controlCenterModel.busy
                            onValueCommitted: value => root.controlCenterModel.setMicVolume(value)
                        }

                        PanelSeparator {
                            visible: root.controlCenterModel.brightness >= 0
                            Layout.topMargin: 2
                            Layout.bottomMargin: 2
                        }

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.leftMargin: 6
                            Layout.rightMargin: 6
                            visible: root.controlCenterModel.brightness >= 0

                            IconText {
                                Layout.alignment: Qt.AlignVCenter
                                Layout.rightMargin: Theme.spacingSm
                                text: Icons.brightness
                                color: Theme.accent
                                font.pixelSize: Theme.fontBodySmallSize
                            }

                            UiText {
                                Layout.fillWidth: true
                                text: "Brightness"
                                font.pixelSize: Theme.fontBodySmallSize
                                font.bold: true
                            }

                            UiText {
                                text: root.controlCenterModel.brightness + "%"
                                color: Theme.textMuted
                                font.pixelSize: Theme.fontBodySmallSize
                            }
                        }

                        PanelSlider {
                            Layout.fillWidth: true
                            Layout.leftMargin: 6
                            Layout.rightMargin: 6
                            visible: root.controlCenterModel.brightness >= 0
                            value: Math.max(0, root.controlCenterModel.brightness)
                            minimum: 0
                            maximum: 100
                            step: 5
                            enabled: !root.controlCenterModel.busy
                            onValueCommitted: value => root.controlCenterModel.setBrightness(value)
                        }
                    }

                    SectionLabel {
                        label: "Power Mode"
                        Layout.topMargin: 2
                        visible: root.controlCenterModel.powerProfiles.length > 0
                    }

                    GroupCard {
                        visible: root.controlCenterModel.powerProfiles.length > 0

                        RowLayout {
                            Layout.fillWidth: true
                            Layout.leftMargin: 4
                            Layout.rightMargin: 4
                            Layout.topMargin: 2
                            Layout.bottomMargin: 2
                            spacing: Theme.spacingSm

                            Repeater {
                                model: root.controlCenterModel.powerProfiles

                                delegate: ShellButton {
                                    id: powerButton

                                    required property var modelData

                                    Layout.fillWidth: true
                                    label: root.powerProfileLabel(powerButton.modelData)
                                    leadingLabel: root.powerProfileIcon(powerButton.modelData)
                                    primary: root.controlCenterModel.powerProfile === powerButton.modelData
                                    enabled: !root.controlCenterModel.busy
                                    onActivated: root.controlCenterModel.setPowerProfile(powerButton.modelData)
                                }
                            }
                        }
                    }

                    SectionLabel {
                        label: "Settings"
                        Layout.topMargin: 2
                    }

                    GroupCard {
                        MenuRow {
                            Layout.fillWidth: true
                            label: "Notifications"
                            leadingLabel: Icons.notifications
                            detail: root.notificationModel.history.length > 0
                                ? root.notificationModel.history.length + " recent" : "History"
                            navigates: true
                            onActivated: {
                                root.controlCenterModel.close();
                                root.notificationModel.openHistory();
                            }
                        }

                        MenuRow {
                            Layout.fillWidth: true
                            label: "Network"
                            leadingLabel: Icons.network
                            navigates: true
                            onActivated: root.controlCenterModel.setPage("network")
                        }

                        MenuRow {
                            Layout.fillWidth: true
                            label: "Bluetooth"
                            leadingLabel: Icons.bluetooth
                            navigates: true
                            onActivated: root.controlCenterModel.setPage("bluetooth")
                        }

                        MenuRow {
                            Layout.fillWidth: true
                            label: "Audio"
                            leadingLabel: root.controlCenterModel.sinkType === "bluetooth"
                                ? Icons.bluetoothAudio
                                : root.controlCenterModel.sinkType === "headphones"
                                    ? Icons.headphones : Icons.speaker
                            detail: root.controlCenterModel.sinkSummary
                            navigates: true
                            onActivated: root.controlCenterModel.setPage("audio")
                        }

                        MenuRow {
                            Layout.fillWidth: true
                            label: "Display"
                            leadingLabel: Icons.display
                            detail: "Resolution & monitors"
                            navigates: true
                            enabled: !root.controlCenterModel.busy
                            onActivated: root.launchPicker("display-properties")
                        }

                        MenuRow {
                            Layout.fillWidth: true
                            label: "Session"
                            leadingLabel: Icons.session
                            detail: root.controlCenterModel.username.length > 0
                                ? root.controlCenterModel.username + "@" + root.controlCenterModel.hostname : ""
                            navigates: true
                            onActivated: root.controlCenterModel.setPage("session")
                        }

                        MenuRow {
                            Layout.fillWidth: true
                            label: "Quick Actions"
                            leadingLabel: Icons.quickActions
                            navigates: true
                            onActivated: root.controlCenterModel.setPage("actions")
                        }

                    }
                }

                // ---------------- Network ----------------
                ColumnLayout {
                    Layout.fillWidth: true
                    visible: root.controlCenterModel.page === "network"
                    spacing: Theme.spacingSm

                    ToggleRow {
                        label: "Wi-Fi"
                        leadingLabel: Icons.wifi
                        detail: !root.controlCenterModel.wifiEnabled
                            ? "Disabled"
                            : root.controlCenterModel.wifiSsid.length > 0
                                ? "Connected to " + root.controlCenterModel.wifiSsid
                                : root.controlCenterModel.wifiSearching
                                    ? "Searching for networks..." : "Not connected"
                        checked: root.controlCenterModel.wifiEnabled
                        toggleBusy: root.controlCenterModel.busy
                        onToggled: root.controlCenterModel.toggleWifi()
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        visible: root.controlCenterModel.wifiEnabled

                        UiText {
                            Layout.fillWidth: true
                            text: "Available networks"
                            color: Theme.textMuted
                            font.pixelSize: Theme.fontBodySmallSize
                            font.bold: true
                            font.letterSpacing: Theme.panelMetaLetterSpacing
                        }

                        ShellButton {
                            label: "Rescan"
                            leadingLabel: Icons.refresh
                            enabled: !root.controlCenterModel.busy
                            onActivated: root.controlCenterModel.rescanWifi()
                        }
                    }

                    UiText {
                        Layout.fillWidth: true
                        visible: root.controlCenterModel.wifiEnabled
                            && root.controlCenterModel.networks.length === 0
                            && !root.controlCenterModel.wifiSearching
                        text: "No networks found"
                        color: Theme.textMuted
                        font.pixelSize: Theme.fontBodySmallSize
                        horizontalAlignment: Text.AlignHCenter
                    }

                    Repeater {
                        model: root.controlCenterModel.networks

                        delegate: ColumnLayout {
                            id: networkDelegate

                            required property var modelData

                            Layout.fillWidth: true
                            spacing: 2

                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 44
                                radius: Theme.smallRadius
                                color: networkDelegate.modelData.inUse
                                    ? Theme.controlSelectedFill : Theme.controlNormalFill
                                border.color: networkDelegate.modelData.inUse
                                    ? Theme.accent : Theme.controlNormalBorder
                                border.width: Theme.controlBorderWidth

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 6
                                    spacing: 8

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 0

                                        Text {
                                            Layout.fillWidth: true
                                            text: networkDelegate.modelData.ssid
                                            color: networkDelegate.modelData.inUse ? Theme.textStrong : Theme.text
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Theme.fontBodySmallSize
                                            font.bold: true
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: root.securityLabel(networkDelegate.modelData.security)
                                                + " · " + networkDelegate.modelData.signal + "%"
                                                + (networkDelegate.modelData.saved ? " · Saved" : "")
                                            color: networkDelegate.modelData.inUse ? Theme.text : Theme.textMuted
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Theme.fontCaptionSize
                                            elide: Text.ElideRight
                                        }
                                    }

                                    ShellButton {
                                        label: networkDelegate.modelData.inUse ? "Disconnect" : "Connect"
                                        danger: networkDelegate.modelData.inUse
                                        enabled: !root.controlCenterModel.busy
                                        onActivated: {
                                            if (networkDelegate.modelData.inUse)
                                                root.controlCenterModel.disconnectWifi();
                                            else
                                                root.requestNetwork(networkDelegate.modelData);
                                        }
                                    }

                                    Rectangle {
                                        visible: root.networkHasMenu(networkDelegate.modelData)
                                        Layout.preferredWidth: Theme.closeButtonSize - Theme.listSpacing
                                        Layout.preferredHeight: Theme.closeButtonSize - Theme.listSpacing
                                        radius: Theme.controlRadius
                                        color: menuButtonMouse.containsMouse
                                            ? Theme.controlHoverFill : Theme.transparent
                                        border.color: root.networkMenuSsid === networkDelegate.modelData.ssid
                                            ? Theme.accent
                                            : menuButtonMouse.containsMouse
                                                ? Theme.controlHoverBorder : Theme.controlNormalBorder
                                        border.width: Theme.controlBorderWidth

                                        IconText {
                                            anchors.centerIn: parent
                                            text: Icons.moreVertical
                                            color: menuButtonMouse.containsMouse
                                                ? Theme.controlHoverText : Theme.menuMutedText
                                            font.pixelSize: Theme.fontBodySmallSize
                                        }

                                        MouseArea {
                                            id: menuButtonMouse

                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.toggleNetworkMenu(networkDelegate.modelData.ssid)
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                visible: root.networkMenuSsid === networkDelegate.modelData.ssid
                                implicitHeight: visible ? networkMenuColumn.implicitHeight + 10 : 0
                                radius: Theme.smallRadius
                                color: Theme.bg
                                border.color: Theme.borderStrong
                                border.width: Theme.controlBorderWidth

                                ColumnLayout {
                                    id: networkMenuColumn

                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.margins: 5
                                    spacing: Theme.spacingXxs

                                    MenuActionItem {
                                        visible: networkDelegate.modelData.security.length > 0
                                            && (networkDelegate.modelData.saved
                                                || networkDelegate.modelData.inUse)
                                        label: "Change password"
                                        icon: Icons.key
                                        onActivated: root.openPasswordPrompt(
                                            networkDelegate.modelData.ssid, "change")
                                    }

                                    MenuActionItem {
                                        visible: networkDelegate.modelData.saved
                                        label: "Forget network"
                                        icon: Icons.trash
                                        danger: true
                                        onActivated: root.forgetNetwork(networkDelegate.modelData)
                                    }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                visible: root.passwordSsid === networkDelegate.modelData.ssid
                                implicitHeight: visible ? 42 : 0
                                radius: Theme.smallRadius
                                color: Theme.surface
                                border.color: Theme.borderStrong
                                border.width: Theme.controlBorderWidth

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.margins: 5
                                    spacing: 6

                                    Rectangle {
                                        Layout.fillWidth: true
                                        Layout.fillHeight: true
                                        radius: Theme.controlRadius
                                        color: Theme.bg
                                        border.color: passwordInput.activeFocus
                                            ? Theme.accent : Theme.controlNormalBorder
                                        border.width: Theme.controlBorderWidth

                                        TextInput {
                                            id: passwordInput

                                            anchors.fill: parent
                                            anchors.leftMargin: 8
                                            anchors.rightMargin: 8
                                            color: Theme.text
                                            selectionColor: Theme.accent
                                            selectedTextColor: Theme.accentText
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Theme.fontBodySmallSize
                                            verticalAlignment: TextInput.AlignVCenter
                                            echoMode: TextInput.Password
                                            selectByMouse: true
                                            clip: true
                                            onTextEdited: root.passwordText = text
                                            onAccepted: root.submitPassword(networkDelegate.modelData.ssid)
                                            onVisibleChanged: {
                                                if (visible) {
                                                    text = "";
                                                    Qt.callLater(function() {
                                                        passwordInput.forceActiveFocus();
                                                    });
                                                }
                                            }
                                        }

                                        Text {
                                            anchors.left: parent.left
                                            anchors.right: parent.right
                                            anchors.leftMargin: 8
                                            anchors.rightMargin: 8
                                            anchors.verticalCenter: parent.verticalCenter
                                            z: 1
                                            visible: passwordInput.text.length === 0
                                            text: (root.passwordMode === "change"
                                                ? "New password for " : "Password for ")
                                                + networkDelegate.modelData.ssid
                                            color: Theme.placeholder
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Theme.fontBodySmallSize
                                            elide: Text.ElideRight
                                        }
                                    }

                                    ShellButton {
                                        label: root.passwordMode === "change" ? "Save" : "Connect"
                                        enabled: root.passwordText.length > 0
                                            && !root.controlCenterModel.busy
                                        onActivated: root.submitPassword(networkDelegate.modelData.ssid)
                                    }

                                    ShellButton {
                                        label: "Cancel"
                                        onActivated: root.clearPasswordPrompt()
                                    }
                                }
                            }
                        }
                    }
                }

                // ---------------- Bluetooth ----------------
                ColumnLayout {
                    Layout.fillWidth: true
                    visible: root.controlCenterModel.page === "bluetooth"
                    spacing: Theme.spacingSm

                    ToggleRow {
                        label: "Bluetooth"
                        leadingLabel: Icons.bluetooth
                        detail: !root.controlCenterModel.bluetoothPowered
                            ? "Disabled"
                            : (root.controlCenterModel.bluetoothDiscovering
                                || root.controlCenterModel.bluetoothSearching)
                                ? "Searching for devices..." : "Ready"
                        checked: root.controlCenterModel.bluetoothPowered
                        toggleBusy: root.controlCenterModel.busy
                        onToggled: root.controlCenterModel.toggleBluetooth()
                    }

                    RowLayout {
                        Layout.fillWidth: true
                        visible: root.controlCenterModel.bluetoothPowered

                        UiText {
                            Layout.fillWidth: true
                            text: "Devices"
                            color: Theme.textMuted
                            font.pixelSize: Theme.fontBodySmallSize
                            font.bold: true
                            font.letterSpacing: Theme.panelMetaLetterSpacing
                        }

                        ShellButton {
                            label: "Scan"
                            leadingLabel: root.controlCenterModel.bluetoothDiscovering
                                || root.controlCenterModel.bluetoothSearching
                                ? Icons.refresh : Icons.bluetooth
                            enabled: root.controlCenterModel.bluetoothPowered
                                && !root.controlCenterModel.busy
                                && !root.controlCenterModel.bluetoothDiscovering
                                && !root.controlCenterModel.bluetoothSearching
                            onActivated: root.controlCenterModel.startBluetoothScan()
                        }
                    }

                    UiText {
                        Layout.fillWidth: true
                        visible: root.controlCenterModel.bluetoothPowered
                            && root.controlCenterModel.btDevices.length === 0
                            && !root.controlCenterModel.bluetoothDiscovering
                            && !root.controlCenterModel.bluetoothSearching
                        text: "No devices known"
                        color: Theme.textMuted
                        font.pixelSize: Theme.fontBodySmallSize
                        horizontalAlignment: Text.AlignHCenter
                    }

                    Repeater {
                        model: root.controlCenterModel.btDevices

                        delegate: ColumnLayout {
                            id: deviceDelegate

                            required property var modelData

                            Layout.fillWidth: true
                            visible: root.controlCenterModel.bluetoothPowered
                            spacing: 2

                            Rectangle {
                                Layout.fillWidth: true
                                implicitHeight: 44
                                radius: Theme.smallRadius
                                color: deviceDelegate.modelData.connected
                                    ? Theme.controlSelectedFill : Theme.controlNormalFill
                                border.color: deviceDelegate.modelData.connected
                                    ? Theme.accent : Theme.controlNormalBorder
                                border.width: Theme.controlBorderWidth

                                RowLayout {
                                    anchors.fill: parent
                                    anchors.leftMargin: 10
                                    anchors.rightMargin: 6
                                    spacing: 8

                                    IconText {
                                        Layout.alignment: Qt.AlignVCenter
                                        text: root.bluetoothIcon(deviceDelegate.modelData)
                                        color: deviceDelegate.modelData.connected ? Theme.textStrong : Theme.textMuted
                                        font.pixelSize: Theme.fontBodySize
                                    }

                                    ColumnLayout {
                                        Layout.fillWidth: true
                                        spacing: 0

                                        Text {
                                            Layout.fillWidth: true
                                            text: deviceDelegate.modelData.name
                                            color: deviceDelegate.modelData.connected ? Theme.textStrong : Theme.text
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Theme.fontBodySmallSize
                                            font.bold: true
                                            elide: Text.ElideRight
                                        }

                                        Text {
                                            Layout.fillWidth: true
                                            text: deviceDelegate.modelData.mac
                                                + (deviceDelegate.modelData.connected ? " · Connected"
                                                    : deviceDelegate.modelData.paired ? " · Paired" : " · Available")
                                            color: deviceDelegate.modelData.connected ? Theme.text : Theme.textMuted
                                            font.family: Theme.fontFamily
                                            font.pixelSize: Theme.fontCaptionSize
                                            elide: Text.ElideRight
                                        }
                                    }

                                    ShellButton {
                                        label: deviceDelegate.modelData.connected ? "Disconnect"
                                            : deviceDelegate.modelData.paired ? "Connect" : "Pair"
                                        danger: deviceDelegate.modelData.connected
                                        enabled: !root.controlCenterModel.busy
                                        onActivated: {
                                            if (deviceDelegate.modelData.connected)
                                                root.controlCenterModel.btDisconnect(deviceDelegate.modelData.mac);
                                            else if (deviceDelegate.modelData.paired)
                                                root.controlCenterModel.btConnect(deviceDelegate.modelData.mac);
                                            else
                                                root.controlCenterModel.btPair(deviceDelegate.modelData.mac);
                                        }
                                    }

                                    Rectangle {
                                        visible: root.bluetoothHasMenu(deviceDelegate.modelData)
                                        Layout.preferredWidth: Theme.closeButtonSize - Theme.listSpacing
                                        Layout.preferredHeight: Theme.closeButtonSize - Theme.listSpacing
                                        radius: Theme.controlRadius
                                        color: bluetoothMenuButtonMouse.containsMouse
                                            ? Theme.controlHoverFill : Theme.transparent
                                        border.color: root.bluetoothMenuMac === deviceDelegate.modelData.mac
                                            ? Theme.accent
                                            : bluetoothMenuButtonMouse.containsMouse
                                                ? Theme.controlHoverBorder : Theme.controlNormalBorder
                                        border.width: Theme.controlBorderWidth

                                        IconText {
                                            anchors.centerIn: parent
                                            text: Icons.moreVertical
                                            color: bluetoothMenuButtonMouse.containsMouse
                                                ? Theme.controlHoverText : Theme.menuMutedText
                                            font.pixelSize: Theme.fontBodySmallSize
                                        }

                                        MouseArea {
                                            id: bluetoothMenuButtonMouse

                                            anchors.fill: parent
                                            hoverEnabled: true
                                            cursorShape: Qt.PointingHandCursor
                                            onClicked: root.toggleBluetoothMenu(deviceDelegate.modelData.mac)
                                        }
                                    }
                                }
                            }

                            Rectangle {
                                Layout.fillWidth: true
                                visible: root.bluetoothMenuMac === deviceDelegate.modelData.mac
                                implicitHeight: visible ? bluetoothMenuColumn.implicitHeight + 10 : 0
                                radius: Theme.smallRadius
                                color: Theme.bg
                                border.color: Theme.borderStrong
                                border.width: Theme.controlBorderWidth

                                ColumnLayout {
                                    id: bluetoothMenuColumn

                                    anchors.left: parent.left
                                    anchors.right: parent.right
                                    anchors.top: parent.top
                                    anchors.margins: 5
                                    spacing: Theme.spacingXxs

                                    MenuActionItem {
                                        label: "Forget device"
                                        icon: Icons.trash
                                        danger: true
                                        onActivated: root.forgetBluetooth(deviceDelegate.modelData)
                                    }
                                }
                            }
                        }
                    }
                }

                // ---------------- Audio ----------------
                ColumnLayout {
                    Layout.fillWidth: true
                    visible: root.controlCenterModel.page === "audio"
                    spacing: Theme.spacingSm

                    SectionLabel {
                        label: "Output"
                    }

                    GroupCard {
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.leftMargin: 6
                            Layout.rightMargin: 6

                            IconText {
                                Layout.alignment: Qt.AlignVCenter
                                Layout.rightMargin: Theme.spacingSm
                                text: root.controlCenterModel.sinkType === "bluetooth"
                                    ? Icons.bluetoothAudio
                                    : root.controlCenterModel.sinkType === "headphones"
                                        ? Icons.headphones : Icons.speaker
                                color: Theme.accent
                                font.pixelSize: Theme.fontBodySmallSize
                            }

                            UiText {
                                Layout.fillWidth: true
                                text: root.controlCenterModel.sinkLabel
                                font.pixelSize: Theme.fontBodySmallSize
                                font.bold: true
                                elide: Text.ElideRight
                            }

                            UiText {
                                text: root.controlCenterModel.volumeMuted
                                    ? "Muted" : root.controlCenterModel.volume + "%"
                                color: Theme.textMuted
                                font.pixelSize: Theme.fontBodySmallSize
                            }

                            ShellButton {
                                label: root.controlCenterModel.volumeMuted ? "Unmute" : "Mute"
                                leadingLabel: root.controlCenterModel.volumeMuted ? Icons.volumeMuted : Icons.volume
                                enabled: !root.controlCenterModel.busy
                                onActivated: root.controlCenterModel.toggleVolumeMute()
                            }
                        }

                        PanelSlider {
                            Layout.fillWidth: true
                            Layout.leftMargin: 6
                            Layout.rightMargin: 6
                            value: root.controlCenterModel.volume
                            minimum: 0
                            maximum: 100
                            step: 5
                            muted: root.controlCenterModel.volumeMuted
                            enabled: !root.controlCenterModel.busy
                            onValueCommitted: value => root.controlCenterModel.setVolume(value)
                        }

                        PanelSeparator {
                            Layout.topMargin: 2
                            Layout.bottomMargin: 2
                            visible: root.controlCenterModel.sinks.length > 1
                        }

                        Repeater {
                            model: root.controlCenterModel.sinks

                            delegate: MenuRow {
                                id: sinkRow

                                required property var modelData

                                Layout.fillWidth: true
                                visible: root.controlCenterModel.sinks.length > 1
                                label: sinkRow.modelData.type === "bluetooth"
                                    ? (sinkRow.modelData.deviceName.length > 0
                                        ? "Bluetooth · " + sinkRow.modelData.deviceName : "Bluetooth")
                                    : sinkRow.modelData.type === "headphones"
                                        ? "Headphones" : sinkRow.modelData.description
                                leadingLabel: sinkRow.modelData.type === "bluetooth"
                                    ? Icons.bluetoothAudio
                                    : sinkRow.modelData.type === "headphones"
                                        ? Icons.headphones : Icons.speaker
                                detail: sinkRow.modelData.isDefault ? "Default" : ""
                                active: sinkRow.modelData.isDefault
                                enabled: !sinkRow.modelData.isDefault
                                    && !root.controlCenterModel.busy
                                onActivated: root.controlCenterModel.setSink(sinkRow.modelData.name)
                            }
                        }
                    }

                    SectionLabel {
                        label: "Input"
                        Layout.topMargin: 2
                    }

                    GroupCard {
                        RowLayout {
                            Layout.fillWidth: true
                            Layout.leftMargin: 6
                            Layout.rightMargin: 6

                            IconText {
                                Layout.alignment: Qt.AlignVCenter
                                Layout.rightMargin: Theme.spacingSm
                                text: Icons.microphone
                                color: Theme.accent
                                font.pixelSize: Theme.fontBodySmallSize
                            }

                            UiText {
                                Layout.fillWidth: true
                                text: root.controlCenterModel.sourceDescription.length > 0
                                    ? root.controlCenterModel.sourceDescription : "Default input"
                                font.pixelSize: Theme.fontBodySmallSize
                                font.bold: true
                                elide: Text.ElideRight
                            }

                            UiText {
                                text: root.controlCenterModel.micMuted
                                    ? "Muted" : root.controlCenterModel.micVolume + "%"
                                color: Theme.textMuted
                                font.pixelSize: Theme.fontBodySmallSize
                            }

                            ShellButton {
                                label: root.controlCenterModel.micMuted ? "Unmute" : "Mute"
                                leadingLabel: root.controlCenterModel.micMuted ? Icons.microphoneMuted : Icons.microphone
                                enabled: !root.controlCenterModel.busy
                                onActivated: root.controlCenterModel.toggleMicMute()
                            }
                        }

                        PanelSlider {
                            Layout.fillWidth: true
                            Layout.leftMargin: 6
                            Layout.rightMargin: 6
                            value: root.controlCenterModel.micVolume
                            minimum: 0
                            maximum: 100
                            step: 5
                            muted: root.controlCenterModel.micMuted
                            enabled: !root.controlCenterModel.busy
                            onValueCommitted: value => root.controlCenterModel.setMicVolume(value)
                        }

                        PanelSeparator {
                            Layout.topMargin: 2
                            Layout.bottomMargin: 2
                            visible: root.controlCenterModel.sources.length > 1
                        }

                        Repeater {
                            model: root.controlCenterModel.sources

                            delegate: MenuRow {
                                id: sourceRow

                                required property var modelData

                                Layout.fillWidth: true
                                visible: root.controlCenterModel.sources.length > 1
                                label: sourceRow.modelData.description
                                leadingLabel: Icons.microphone
                                detail: sourceRow.modelData.isDefault ? "Default" : ""
                                active: sourceRow.modelData.isDefault
                                enabled: !sourceRow.modelData.isDefault
                                    && !root.controlCenterModel.busy
                                onActivated: root.controlCenterModel.setSource(sourceRow.modelData.name)
                            }
                        }
                    }
                }

                // ---------------- Session ----------------
                ColumnLayout {
                    Layout.fillWidth: true
                    visible: root.controlCenterModel.page === "session"
                    spacing: Theme.spacingSm

                    RowLayout {
                        Layout.fillWidth: true
                        visible: root.controlCenterModel.username.length > 0
                        spacing: Theme.spacingSm

                        IconText {
                            Layout.alignment: Qt.AlignVCenter
                            text: Icons.user
                            color: Theme.accent
                            font.pixelSize: Theme.fontBodySmallSize
                        }

                        UiText {
                            Layout.fillWidth: true
                            text: root.controlCenterModel.username + "@" + root.controlCenterModel.hostname
                            color: Theme.textMuted
                            font.pixelSize: Theme.fontBodySmallSize
                        }
                    }

                    ShellButton {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 38
                        label: "Lock Screen"
                        leadingLabel: Icons.lock
                        primary: true
                        compact: false
                        enabled: !root.controlCenterModel.busy
                        onActivated: root.runSession("lock")
                    }

                    ShellButton {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 38
                        label: "Sleep"
                        leadingLabel: Icons.sleep
                        compact: false
                        enabled: !root.controlCenterModel.busy
                        onActivated: root.runSession("suspend")
                    }

                    ShellButton {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 38
                        label: "Hibernate"
                        leadingLabel: Icons.hibernate
                        compact: false
                        enabled: !root.controlCenterModel.busy
                        onActivated: root.runSession("hibernate")
                    }

                    ShellButton {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 38
                        label: root.sessionLabel("logout", "Log Out", "Confirm Log Out")
                        leadingLabel: Icons.logout
                        danger: true
                        compact: false
                        enabled: !root.controlCenterModel.busy
                        onActivated: root.runSession("logout")
                    }

                    ShellButton {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 38
                        label: root.sessionLabel("reboot", "Reboot", "Confirm Reboot")
                        leadingLabel: Icons.reboot
                        danger: true
                        compact: false
                        enabled: !root.controlCenterModel.busy
                        onActivated: root.runSession("reboot")
                    }

                    ShellButton {
                        Layout.fillWidth: true
                        Layout.preferredHeight: 38
                        label: root.sessionLabel("shutdown", "Shut Down", "Confirm Shut Down")
                        leadingLabel: Icons.shutdown
                        danger: true
                        compact: false
                        enabled: !root.controlCenterModel.busy
                        onActivated: root.runSession("shutdown")
                    }

                    UiText {
                        Layout.fillWidth: true
                        visible: root.armedAction.length > 0
                        text: "Click the same button again to confirm"
                        color: Theme.textMuted
                        font.pixelSize: Theme.fontCaptionSize
                        horizontalAlignment: Text.AlignHCenter
                    }
                }

                // ---------------- Quick Actions ----------------
                ColumnLayout {
                    Layout.fillWidth: true
                    visible: root.controlCenterModel.page === "actions"
                    spacing: Theme.spacingSm

                    SectionLabel {
                        label: "Session maintenance"
                    }

                    GroupCard {
                        MenuRow {
                            Layout.fillWidth: true
                            label: "Reload i3"
                            leadingLabel: Icons.refresh
                            navigates: true
                            enabled: !root.controlCenterModel.busy
                            onActivated: root.controlCenterModel.runQuickAction("reload-i3")
                        }

                        MenuRow {
                            Layout.fillWidth: true
                            label: "Restart Polybar"
                            leadingLabel: Icons.restart
                            navigates: true
                            enabled: !root.controlCenterModel.busy
                            onActivated: root.controlCenterModel.runQuickAction("restart-polybar")
                        }

                        MenuRow {
                            Layout.fillWidth: true
                            label: "Restart Picom"
                            leadingLabel: Icons.restart
                            navigates: true
                            enabled: !root.controlCenterModel.busy
                            onActivated: root.controlCenterModel.runQuickAction("restart-picom")
                        }

                        MenuRow {
                            Layout.fillWidth: true
                            label: "Restart Quickshell"
                            leadingLabel: Icons.restart
                            navigates: true
                            enabled: !root.controlCenterModel.busy
                            onActivated: root.controlCenterModel.runQuickAction("restart-quickshell")
                        }
                    }

                    SectionLabel {
                        label: "Wallpaper & Polybar"
                        Layout.topMargin: 2
                    }

                    GroupCard {
                        MenuRow {
                            Layout.fillWidth: true
                            label: "Next Wallpaper"
                            leadingLabel: Icons.next
                            navigates: true
                            enabled: !root.controlCenterModel.busy
                            onActivated: root.controlCenterModel.runQuickAction("next-wallpaper")
                        }

                        MenuRow {
                            Layout.fillWidth: true
                            label: "Reload Wallpaper"
                            leadingLabel: Icons.refresh
                            navigates: true
                            enabled: !root.controlCenterModel.busy
                            onActivated: root.controlCenterModel.runQuickAction("reload-wallpaper")
                        }

                        MenuRow {
                            Layout.fillWidth: true
                            label: "Wallpaper Picker"
                            leadingLabel: Icons.wallpaper
                            navigates: true
                            enabled: !root.controlCenterModel.busy
                            onActivated: root.launchPicker("wallpaper-picker")
                        }

                        MenuRow {
                            Layout.fillWidth: true
                            label: "Polybar Style Picker"
                            leadingLabel: Icons.palette
                            navigates: true
                            enabled: !root.controlCenterModel.busy
                            onActivated: root.launchPicker("polybar-style")
                        }
                    }
                }

            }
        }

        PanelScrollBar {
            flickable: menuFlick
            anchors.top: parent.top
            anchors.bottom: parent.bottom
            anchors.right: parent.right
            anchors.rightMargin: Theme.scaledSize(2)
        }
    }
}
