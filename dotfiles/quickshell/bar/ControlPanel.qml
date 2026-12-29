import QtQuick
import Quickshell
import Quickshell.Bluetooth
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Services.Pipewire
import "../common"

// Right side of the clock menu: audio, Bluetooth, Wi-Fi. One device list open at a time.
Column {
    id: root
    spacing: 16

    property bool active: false
    // Section whose list is open ("" = none)
    property string openSection: ""

    // Wi-Fi network waiting for a password; the bar takes the keyboard meanwhile (Bar.qml).
    property var pendingNetwork: null
    property string passwordText: ""
    signal passwordCancelled

    function toggleSection(key: string): void {
        openSection = openSection === key ? "" : key;
    }

    function submitPassword(): void {
        if (!pendingNetwork || passwordText === "") {
            cancelPassword();
            return;
        }
        // WPA needs 8-63 characters; NetworkManager would save a shorter one and fail later.
        if (passwordText.length < 8 || passwordText.length > 63) {
            wifiError = "Wi-Fi passwords are 8–63 characters";
            return;
        }
        startConnecting(pendingNetwork, true);
        pendingNetwork.connectWithPsk(passwordText);
        clearPrompt();
    }

    function clearPrompt(): void {
        pendingNetwork = null;
        passwordCancelled();
    }

    // On giving up, let NetworkManager reconnect by itself again.
    function cancelPassword(): void {
        clearPrompt();
        if (!connectingNetwork)
            releaseAutoconnect();
    }

    // Autoconnect off while switching, so a failed attempt doesn't fall back to the old network.
    property var heldDevice: null
    property bool heldAutoconnect: true

    function holdAutoconnect(): void {
        const device = wifi.device;
        if (heldDevice || !device)
            return;
        heldDevice = device;
        heldAutoconnect = device.autoconnect;
        device.autoconnect = false;
    }

    function releaseAutoconnect(): void {
        if (!heldDevice)
            return;
        heldDevice.autoconnect = heldAutoconnect;
        heldDevice = null;
    }

    // Restore autoconnect on reload or quit
    Component.onDestruction: releaseAutoconnect()

    function pickNetwork(n): void {
        if (n.connected) {
            n.disconnect();
        } else if (n.known || n.security === WifiSecurityType.Open) {
            startConnecting(n, false);
            n.connect();
        } else {
            wifiError = "";
            pendingNetwork = n;
        }
    }

    // Network being joined, and whether a password was typed (then failure = wrong password).
    property var connectingNetwork: null
    property bool connectingWithPassword: false
    property bool sawConnecting: false
    property string wifiError: ""

    function startConnecting(n, withPassword: bool): void {
        wifiError = "";
        connectingNetwork = n;
        connectingWithPassword = withPassword;
        sawConnecting = false;
        connectWatchdog.restart();
        holdAutoconnect();
    }

    function failMessage(reason): string {
        switch (reason) {
        case ConnectionFailReason.NoSecrets:
            return "wrong password";
        case ConnectionFailReason.WifiAuthTimeout:
            return "wrong password, or the network didn't answer";
        case ConnectionFailReason.WifiNetworkLost:
            return "network out of range";
        case ConnectionFailReason.WifiClientDisconnected:
            return "disconnected while connecting";
        default:
            return connectingWithPassword ? "wrong password?" : "connection failed";
        }
    }

    // Reports a failed join once, whichever check notices first.
    function reportFailure(reason): void {
        const n = connectingNetwork;
        if (!n)
            return;
        wifiError = `Couldn't join ${n.name}: ${failMessage(reason)}`;
        console.info("[wifi] join failed:", n.name, ConnectionFailReason.toString(reason));
        const typed = connectingWithPassword;
        connectingNetwork = null;
        connectWatchdog.stop();
        // Wrong or missing password: forget the saved profile and ask again.
        if (n.security !== WifiSecurityType.Open && (typed || reason === ConnectionFailReason.NoSecrets)) {
            n.forget();
            if (active)
                pendingNetwork = n;
        }
        // Menu closed: the switch is abandoned
        if (!active)
            releaseAutoconnect();
    }

    Connections {
        target: root.connectingNetwork
        function onConnectionFailed(reason): void {
            root.reportFailure(reason);
        }
        function onConnectedChanged(): void {
            if (root.connectingNetwork?.connected) {
                root.connectingNetwork = null;
                root.wifiError = "";
                connectWatchdog.stop();
                root.releaseAutoconnect();
            }
        }
        // Fallback: went from connecting back to disconnected without connecting.
        function onStateChanged(): void {
            const n = root.connectingNetwork;
            if (n?.state === ConnectionState.Connecting)
                root.sawConnecting = true;
            else if (n?.state === ConnectionState.Disconnected && root.sawConnecting)
                failSettle.restart();
        }
    }

    // Let the failure signal, which has the reason, arrive first
    Timer {
        id: failSettle
        interval: 400
        onTriggered: if (root.connectingNetwork && !root.connectingNetwork.connected)
            root.reportFailure(ConnectionFailReason.Unknown)
    }

    // Last resort: nothing connected within 25s
    Timer {
        id: connectWatchdog
        interval: 25000
        onTriggered: if (root.connectingNetwork && !root.connectingNetwork.connected)
            root.reportFailure(ConnectionFailReason.Unknown)
    }

    function pickBluetooth(d): void {
        if (d.connected)
            d.disconnect();
        else if (d.paired)
            d.connect();
        else
            d.pair();
    }

    onActiveChanged: {
        if (active) {
            routeQuery.running = true;
            refreshMonitors();
        } else {
            openSection = "";
            cancelPassword();
            wifiError = "";
            displayPage = false;
        }
    }
    onOpenSectionChanged: if (openSection !== "wifi") cancelPassword()

    readonly property string glyphChevron: String.fromCodePoint(0xF0140)

    // Audio

    // Devices with nothing plugged in, which WirePlumber won't make default; from pw-dump.
    property var unavailable: ({})

    Process {
        id: routeQuery
        command: ["pw-dump"]
        stdout: StdioCollector {
            onStreamFinished: {
                const out = {};
                for (const obj of JSON.parse(text)) {
                    if (obj.type !== "PipeWire:Interface:Device")
                        continue;
                    for (const route of obj.info?.params?.EnumRoute ?? [])
                        if (route.available === "no")
                            for (const d of route.devices ?? [])
                                out[obj.id + ":" + d] = true;
                }
                root.unavailable = out;
            }
        }
    }

    // Pipewire only fills in volume and mute for tracked nodes
    PwObjectTracker {
        objects: Pipewire.nodes.values.filter(n => n.audio && !n.isStream)
    }

    AudioSection {
        visible: !root.displayPage
        width: root.width
        title: "Output"
        isSink: true
        unavailable: root.unavailable
        node: Pipewire.defaultAudioSink
        glyph: String.fromCodePoint(0xF057E)      // volume-high
        mutedGlyph: String.fromCodePoint(0xF0581) // volume-off
        expanded: root.openSection === "output"
        onToggleRequested: root.toggleSection("output")
    }

    AudioSection {
        visible: !root.displayPage
        width: root.width
        title: "Input"
        isSink: false
        unavailable: root.unavailable
        node: Pipewire.defaultAudioSource
        glyph: String.fromCodePoint(0xF036C)      // microphone
        mutedGlyph: String.fromCodePoint(0xF036D) // microphone-off
        expanded: root.openSection === "input"
        onToggleRequested: root.toggleSection("input")
    }

    // Bluetooth

    Column {
        visible: !root.displayPage
        id: bluetooth
        width: root.width
        spacing: 8

        readonly property var adapter: Bluetooth.defaultAdapter
        readonly property bool isOn: adapter?.enabled ?? false
        readonly property bool expanded: root.openSection === "bluetooth"
        readonly property var connectedDevices: Bluetooth.devices.values.filter(d => d.connected)
        readonly property var devices: Bluetooth.devices.values
            .filter(d => d.name !== "")
            .sort((a, b) => (b.connected - a.connected) || (b.paired - a.paired) || a.name.localeCompare(b.name))

        // Scan only while the list is open
        readonly property bool scanning: isOn && expanded && root.active
        onScanningChanged: if (adapter) adapter.discovering = scanning

        SectionTitle {
            width: parent.width
            title: "Bluetooth"
            detail: bluetooth.connectedDevices.length === 1 ? bluetooth.connectedDevices[0].name
                : bluetooth.connectedDevices.length > 1 ? bluetooth.connectedDevices.length + " connected" : ""
        }

        StatusRow {
            width: parent.width
            glyph: String.fromCodePoint(bluetooth.isOn ? 0xF00AF : 0xF00B2) // bluetooth / bluetooth-off
            isOn: bluetooth.isOn
            enabled: bluetooth.adapter !== null
            status: !bluetooth.adapter ? "No adapter"
                : !bluetooth.isOn ? "Off"
                : bluetooth.connectedDevices.length > 0 ? "Connected"
                : bluetooth.adapter.discovering ? "Searching…" : "On"
            expanded: bluetooth.expanded
            onToggled: if (bluetooth.adapter) bluetooth.adapter.enabled = !bluetooth.isOn
            onToggleRequested: root.toggleSection("bluetooth")
        }

        FoldList {
            width: parent.width
            expanded: bluetooth.expanded
            model: bluetooth.isOn ? bluetooth.devices : []
            emptyText: bluetooth.isOn ? "No devices found" : "Bluetooth is off"

            delegate: ListRow {
                required property BluetoothDevice modelData
                width: ListView.view.width
                text: modelData.name
                detail: modelData.connected
                    ? (modelData.batteryAvailable ? Math.round(modelData.battery * 100) + "%" : "Connected")
                    : modelData.pairing ? "Pairing…" : modelData.paired ? "Paired" : ""
                current: modelData.connected
                onClicked: root.pickBluetooth(modelData)
            }
        }
    }

    // Wi-Fi

    Column {
        visible: !root.displayPage
        id: wifi
        width: root.width
        spacing: 8

        readonly property var device: Networking.devices.values.find(d => d.type === DeviceType.Wifi) ?? null
        readonly property bool isOn: Networking.wifiEnabled
        readonly property bool expanded: root.openSection === "wifi"
        readonly property var current: networks.find(n => n.connected) ?? null
        readonly property var networks: (device?.networks.values ?? [])
            .filter(n => n.name !== "")
            .sort((a, b) => (b.connected - a.connected) || (b.known - a.known) || (b.signalStrength - a.signalStrength))

        // Scan only while the list is open
        readonly property bool scanning: isOn && expanded && root.active
        onScanningChanged: if (device) device.scannerEnabled = scanning

        SectionTitle {
            width: parent.width
            title: "Wi-Fi"
            detail: wifi.current?.name ?? ""
        }

        StatusRow {
            width: parent.width
            glyph: String.fromCodePoint(wifi.isOn ? 0xF05A9 : 0xF05AA) // wifi / wifi-off
            isOn: wifi.isOn
            enabled: wifi.device !== null
            status: !wifi.device ? "No Wi-Fi device"
                : !wifi.isOn ? "Off"
                : wifi.current ? "Connected · " + Math.round(wifi.current.signalStrength * 100) + "%"
                : "Not connected"
            expanded: wifi.expanded
            onToggled: Networking.wifiEnabled = !wifi.isOn
            onToggleRequested: root.toggleSection("wifi")
        }

        FoldList {
            width: parent.width
            expanded: wifi.expanded
            model: wifi.isOn ? wifi.networks : []
            emptyText: wifi.isOn ? "Searching…" : "Wi-Fi is off"

            delegate: ListRow {
                required property var modelData
                width: ListView.view.width
                text: modelData.name
                detail: modelData.state === ConnectionState.Connecting ? "Connecting…"
                    : (modelData.connected ? "Connected · " : modelData.known ? "Saved · "
                    : modelData.security === WifiSecurityType.Open ? "Open · " : "")
                    + Math.round(modelData.signalStrength * 100) + "%"
                current: modelData.connected || modelData === root.pendingNetwork
                onClicked: root.pickNetwork(modelData)
            }
        }

        ThemedText {
            visible: root.wifiError !== ""
            width: parent.width
            leftPadding: 8
            rightPadding: 8
            wrapMode: Text.Wrap
            text: root.wifiError
            color: Theme.error
        }

        // Password prompt for a new secured network. Enter connects, Esc cancels.
        Rectangle {
            visible: root.pendingNetwork !== null
            width: parent.width
            height: 30
            radius: 8
            color: Theme.surfaceContainerHigh
            border.color: Theme.primaryContainer
            border.width: 1

            // Hidden field that takes the typing; the box shows dots.
            TextInput {
                id: popupPasswordField
                width: 0
                height: 0
                opacity: 0
                echoMode: TextInput.Password
                onTextChanged: root.passwordText = text
                Keys.onReturnPressed: root.submitPassword()
                Keys.onEnterPressed: root.submitPassword()
                Keys.onEscapePressed: root.cancelPassword()

                Connections {
                    target: root
                    function onPendingNetworkChanged(): void {
                        if (root.pendingNetwork)
                            popupPasswordField.forceActiveFocus();
                    }
                    function onPasswordCancelled(): void {
                        popupPasswordField.text = "";
                    }
                }
            }

            MouseArea {
                anchors.fill: parent
                onClicked: popupPasswordField.forceActiveFocus()
            }

            ThemedText {
                id: prompt
                x: 10
                anchors.verticalCenter: parent.verticalCenter
                text: "Password"
                color: Theme.surfaceVariantText
            }

            ThemedText {
                anchors.left: prompt.right
                anchors.leftMargin: 10
                anchors.right: parent.right
                anchors.rightMargin: 10
                anchors.verticalCenter: parent.verticalCenter
                elide: Text.ElideLeft
                text: "•".repeat(root.passwordText.length) + "▏"
                color: Theme.surfaceText
            }
        }
    }

    // Displays

    // Replaces the sections above while open
    property bool displayPage: false
    onDisplayPageChanged: if (displayPage) refreshMonitors()

    property var monitors: []
    property string selectedOutput: ""

    function refreshMonitors(): void {
        monitorQuery.running = true;
    }

    Process {
        id: monitorQuery
        command: ["hyprctl", "monitors", "all", "-j"]
        stdout: StdioCollector {
            onStreamFinished: {
                root.monitors = JSON.parse(text);
                // Default to the first external screen
                if (!root.monitors.some(m => m.name === root.selectedOutput))
                    root.selectedOutput = (root.monitors.find(m => !m.name.startsWith("eDP"))
                        ?? root.monitors[0])?.name ?? "";
            }
        }
    }

    // Hyprland takes a moment to apply a rule
    Timer {
        id: monitorRefresh
        interval: 800
        onTriggered: root.refreshMonitors()
    }

    readonly property var selectedMonitor: monitors.find(m => m.name === selectedOutput) ?? null
    // Other screens showing their own picture, to place against
    readonly property var otherMonitors: monitors.filter(
        m => m.name !== selectedOutput && !m.disabled && !isMirror(m))

    function isMirror(m): bool {
        return !!m.mirrorOf && m.mirrorOf !== "none";
    }

    function displayMode(m): string {
        return m.disabled ? "off" : isMirror(m) ? "mirror" : "extend";
    }

    function friendlyName(m): string {
        if (m.name.startsWith("eDP"))
            return "Built-in";
        return (m.description || m.name).replace(/\s+0x[0-9a-f]+$/i, "");
    }

    // Size on the desktop: pixels / scale, swapped when rotated 90/270°
    function logicalSize(w: real, h: real, m): var {
        const s = m.scale || 1;
        return (m.transform % 2 === 1) ? { w: h / s, h: w / s } : { w: w / s, h: h / s };
    }

    function currentModeString(m): string {
        return `${m.width}x${m.height}@${m.refreshRate.toFixed(2)}`;
    }

    function sideOf(m, ref): string {
        const a = logicalSize(m.width, m.height, m), b = logicalSize(ref.width, ref.height, ref);
        if (m.x + a.w <= ref.x) return "left";
        if (m.x >= ref.x + b.w) return "right";
        if (m.y + a.h <= ref.y) return "above";
        return "below";
    }

    // Top-left corner that puts a w×h screen on `side` of `ref`
    function positionFor(side: string, w: real, h: real, ref): string {
        const b = logicalSize(ref.width, ref.height, ref);
        let x = ref.x, y = ref.y;
        if (side === "left") x = ref.x - w;
        else if (side === "right") x = ref.x + b.w;
        else {
            x = ref.x + (b.w - w) / 2;
            y = side === "above" ? ref.y - h : ref.y + b.h;
        }
        return `${Math.round(x)}x${Math.round(y)}`;
    }

    // Applies until the config is reloaded, when hyprland.lua's rules apply again.
    function applyRule(spec): void {
        const fields = Object.entries(spec).map(([k, v]) =>
            `${k} = ${typeof v === "string" ? JSON.stringify(v) : v}`);
        Quickshell.execDetached(["hyprctl", "eval", `hl.monitor({ ${fields.join(", ")} })`]);
        monitorRefresh.restart();
    }

    function setDisplayMode(m, mode: string): void {
        const ref = otherMonitors[0];
        if (mode === "off") {
            if (otherMonitors.length > 0)
                applyRule({ output: m.name, disabled: true });
        } else if (mode === "mirror") {
            if (ref)
                applyRule({ output: m.name, mode: "preferred", position: "auto", scale: String(m.scale), mirror: ref.name });
        } else {
            // Back to its own picture: preferred mode, right of the other screen
            applyRule({ output: m.name, mode: "preferred", scale: String(m.scale),
                        position: ref ? positionFor("right", 0, 0, ref) : "auto" });
        }
    }

    function setPosition(m, side: string): void {
        const ref = otherMonitors[0];
        if (!ref)
            return;
        const size = logicalSize(m.width, m.height, m);
        applyRule({ output: m.name, mode: currentModeString(m), scale: String(m.scale),
                    position: positionFor(side, size.w, size.h, ref) });
    }

    function setResolution(m, mode: string): void {
        const ref = otherMonitors[0];
        const [w, h] = mode.split("@")[0].split("x").map(Number);
        const size = logicalSize(w, h, m);
        // Stay on the same side of the other screen, without gaps or overlap
        const position = ref ? positionFor(sideOf(m, ref), size.w, size.h, ref) : `${m.x}x${m.y}`;
        applyRule({ output: m.name, mode: mode, scale: String(m.scale), position: position });
    }

    Column {
        visible: !root.displayPage
        width: root.width
        spacing: 8

        readonly property var enabledMonitors: root.monitors.filter(m => !m.disabled)

        SectionTitle {
            width: parent.width
            title: "Displays"
        }

        StatusRow {
            width: parent.width
            glyph: String.fromCodePoint(0xF0379) // monitor
            isOn: false
            arrowGlyph: String.fromCodePoint(0xF0142) // chevron-right
            status: root.monitors.length <= 1 ? "One screen"
                : root.monitors.some(m => root.isMirror(m)) ? "Mirrored"
                : parent.enabledMonitors.length < root.monitors.length
                    ? `${parent.enabledMonitors.length} of ${root.monitors.length} screens on`
                : `Extended · ${root.monitors.length} screens`
            onToggled: root.displayPage = true
            onToggleRequested: root.displayPage = true
        }
    }

    Column {
        id: displays
        visible: root.displayPage
        width: root.width
        spacing: 8

        readonly property var sel: root.selectedMonitor

        Row {
            spacing: 10
            height: 24

            IconButton {
                width: 24
                glyph: String.fromCodePoint(0xF0141) // chevron-left
                onClicked: root.displayPage = false
            }

            ThemedText {
                anchors.verticalCenter: parent.verticalCenter
                text: "Displays"
                color: Theme.backgroundText
                font.bold: true
            }
        }

        // Arrangement sketch; click a screen to select it. Mirrored and off ones are only below.
        Item {
            id: layout
            width: parent.width
            height: 84

            readonly property var shown: root.monitors.filter(m => !m.disabled && !root.isMirror(m))
            readonly property var bounds: {
                let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
                for (const m of shown) {
                    const s = root.logicalSize(m.width, m.height, m);
                    x0 = Math.min(x0, m.x); y0 = Math.min(y0, m.y);
                    x1 = Math.max(x1, m.x + s.w); y1 = Math.max(y1, m.y + s.h);
                }
                return { x: x0, y: y0, w: x1 - x0, h: y1 - y0 };
            }
            readonly property real fit: shown.length === 0 ? 1
                : Math.min((width - 8) / bounds.w, (height - 8) / bounds.h)

            Repeater {
                model: layout.shown

                Rectangle {
                    required property var modelData
                    readonly property var size: root.logicalSize(modelData.width, modelData.height, modelData)
                    readonly property bool isSelected: modelData.name === root.selectedOutput

                    x: (layout.width - layout.bounds.w * layout.fit) / 2 + (modelData.x - layout.bounds.x) * layout.fit
                    y: (layout.height - layout.bounds.h * layout.fit) / 2 + (modelData.y - layout.bounds.y) * layout.fit
                    width: size.w * layout.fit - 2
                    height: size.h * layout.fit - 2
                    radius: 4
                    color: isSelected ? Theme.primaryContainer : Theme.surfaceContainerHigh
                    border.color: isSelected ? Theme.primary : Theme.outline
                    border.width: 1

                    ThemedText {
                        anchors.centerIn: parent
                        width: parent.width - 6
                        horizontalAlignment: Text.AlignHCenter
                        elide: Text.ElideRight
                        text: root.friendlyName(modelData)
                        color: parent.isSelected ? Theme.backgroundText : Theme.surfaceText
                        font.pixelSize: Theme.fontSize - 2
                    }

                    MouseArea {
                        anchors.fill: parent
                        onClicked: root.selectedOutput = modelData.name
                    }
                }
            }
        }

        Flow {
            width: parent.width
            spacing: 6
            visible: root.monitors.length > 1

            Repeater {
                model: root.monitors

                TextButton {
                    required property var modelData
                    text: root.friendlyName(modelData) + (modelData.disabled ? " · off" : root.isMirror(modelData) ? " · mirror" : "")
                    highlighted: modelData.name === root.selectedOutput
                    onClicked: root.selectedOutput = modelData.name
                }
            }
        }

        Caption { text: "Mode" }

        Row {
            spacing: 6
            Repeater {
                model: [["extend", "Extend"], ["mirror", "Mirror"], ["off", "Off"]]
                TextButton {
                    required property var modelData
                    readonly property string mode: modelData[0]
                    text: modelData[1]
                    highlighted: displays.sel ? root.displayMode(displays.sel) === mode : false
                    // Mirror and off need another screen showing its own picture
                    enabled: !!displays.sel && (mode === "extend" || root.otherMonitors.length > 0)
                    onClicked: root.setDisplayMode(displays.sel, mode)
                }
            }
        }

        Caption {
            visible: positionRow.visible
            text: "Position" + (root.otherMonitors[0] ? ` · next to ${root.friendlyName(root.otherMonitors[0])}` : "")
        }

        Row {
            id: positionRow
            spacing: 6
            visible: !!displays.sel && root.displayMode(displays.sel) === "extend" && root.otherMonitors.length > 0

            Repeater {
                model: [["left", "Left"], ["right", "Right"], ["above", "Above"], ["below", "Below"]]
                TextButton {
                    required property var modelData
                    text: modelData[1]
                    highlighted: positionRow.visible && root.sideOf(displays.sel, root.otherMonitors[0]) === modelData[0]
                    onClicked: root.setPosition(displays.sel, modelData[0])
                }
            }
        }

        Item {
            id: resolutionRow
            visible: !!displays.sel && root.displayMode(displays.sel) === "extend"
            width: parent.width
            height: 24
            property bool expanded: false

            ThemedText {
                anchors.left: parent.left
                anchors.right: resolutionArrow.left
                anchors.rightMargin: 8
                anchors.verticalCenter: parent.verticalCenter
                elide: Text.ElideRight
                textFormat: Text.StyledText
                text: "Resolution" + (displays.sel ? `<font color="${Theme.surfaceVariantText}"> · ${displays.sel.width}×${displays.sel.height} @ ${Math.round(displays.sel.refreshRate)} Hz</font>` : "")
                color: Theme.backgroundText
                font.bold: true
            }

            ExpandButton {
                id: resolutionArrow
                anchors.right: parent.right
                expanded: resolutionRow.expanded
                onClicked: resolutionRow.expanded = !resolutionRow.expanded
            }
        }

        FoldList {
            width: parent.width
            expanded: resolutionRow.expanded && resolutionRow.visible
            emptyText: "No modes reported"
            // "3440x1440@59.97Hz" -> "3440x1440@59.97", unique, biggest and fastest first
            model: displays.sel ? [...new Set((displays.sel.availableModes ?? []).map(s => s.replace(/Hz$/, "")))]
                .sort((a, b) => {
                    const [ra, fa] = a.split("@"), [rb, fb] = b.split("@");
                    const [wa, ha] = ra.split("x").map(Number), [wb, hb] = rb.split("x").map(Number);
                    return (wb * hb - wa * ha) || (Number(fb) - Number(fa));
                }) : []

            delegate: ListRow {
                required property string modelData
                width: ListView.view.width
                text: modelData.split("@")[0].replace("x", " × ")
                detail: Number(modelData.split("@")[1]).toFixed(2) + " Hz"
                current: displays.sel ? modelData === root.currentModeString(displays.sel) : false
                onClicked: root.setResolution(displays.sel, modelData)
            }
        }

        ThemedText {
            width: parent.width
            wrapMode: Text.Wrap
            text: "Changes last until Hyprland's config is reloaded."
            color: Theme.surfaceVariantText
            font.pixelSize: Theme.fontSize - 2
        }
    }

    component Caption: ThemedText {
        color: Theme.backgroundText
        font.bold: true
    }

    // `highlighted` marks the current choice
    component TextButton: Rectangle {
        id: textButton
        property string text
        property bool highlighted: false
        signal clicked

        width: buttonLabel.implicitWidth + 20
        height: 24
        radius: 8
        opacity: enabled ? 1 : 0.45
        color: highlighted ? Theme.primaryContainer
            : textMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
        Behavior on color { ColorAnimation { duration: 150 } }

        ThemedText {
            id: buttonLabel
            anchors.centerIn: parent
            text: textButton.text
            color: textButton.highlighted ? Theme.backgroundText : Theme.surfaceText
        }

        MouseArea {
            id: textMouse
            anchors.fill: parent
            hoverEnabled: true
            onClicked: textButton.clicked()
        }
    }

    // Shared pieces

    component SectionTitle: ThemedText {
        property string title
        property string detail
        elide: Text.ElideRight
        textFormat: Text.StyledText
        text: title + (detail !== "" ? `<font color="${Theme.surfaceVariantText}"> · ${detail}</font>` : "")
        color: Theme.backgroundText
        font.bold: true
    }

    component IconButton: Rectangle {
        id: button
        property string glyph
        property bool highlighted: false
        property color highlightColor: Theme.primaryContainer
        property color highlightText: Theme.backgroundText
        signal clicked

        height: 24
        radius: 8
        opacity: enabled ? 1 : 0.45
        color: highlighted ? highlightColor
            : buttonMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
        Behavior on color { ColorAnimation { duration: 150 } }

        property real glyphRotation: 0

        Text {
            id: glyphText
            anchors.centerIn: parent
            text: button.glyph
            rotation: button.glyphRotation
            Behavior on rotation { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
            color: button.highlighted ? button.highlightText : Theme.surfaceText
            font.family: Theme.iconFont
            font.pixelSize: Theme.iconSize
        }

        MouseArea {
            id: buttonMouse
            anchors.fill: parent
            hoverEnabled: true
            onClicked: button.clicked()
        }
    }

    // Flips to point up when open
    component ExpandButton: IconButton {
        id: expandButton
        property bool expanded
        width: 24
        glyph: String.fromCodePoint(0xF0140) // chevron-down
        highlighted: expanded
        glyphRotation: expanded ? 180 : 0
    }

    // On/off button, status, expand arrow (Bluetooth and Wi-Fi)
    component StatusRow: Item {
        id: statusRow
        property string glyph
        property bool isOn
        property string status
        property bool expanded
        property string arrowGlyph: String.fromCodePoint(0xF0140) // chevron-down
        signal toggled
        signal toggleRequested

        height: 24

        IconButton {
            id: power
            width: 30
            glyph: statusRow.glyph
            highlighted: statusRow.isOn
            highlightColor: Theme.primary
            highlightText: Theme.primaryText
            onClicked: statusRow.toggled()
        }

        ThemedText {
            anchors.left: power.right
            anchors.leftMargin: 12
            anchors.right: arrow.left
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight
            text: statusRow.status
            color: statusRow.isOn ? Theme.surfaceText : Theme.surfaceVariantText
        }

        ExpandButton {
            id: arrow
            anchors.right: parent.right
            glyph: statusRow.arrowGlyph
            expanded: statusRow.expanded
            onClicked: statusRow.toggleRequested()
        }
    }

    // Scrolls past 3 rows
    component FoldList: Item {
        id: fold
        property bool expanded
        property alias model: list.model
        property alias delegate: list.delegate
        property string emptyText
        readonly property alias view: list

        readonly property real openHeight: list.count === 0 ? 26 : Math.min(list.contentHeight, 3 * 26 + 2 * list.spacing)
        height: expanded ? openHeight : 0
        Behavior on height { NumberAnimation { duration: 200; easing.type: Easing.OutCubic } }
        visible: height > 0
        clip: true

        ListView {
            id: list
            anchors.fill: parent
            spacing: 4
            boundsBehavior: Flickable.StopAtBounds
        }

        ThemedText {
            x: 8
            height: 26
            verticalAlignment: Text.AlignVCenter
            visible: list.count === 0
            text: fold.emptyText
            color: Theme.surfaceVariantText
        }
    }

    component ListRow: Rectangle {
        id: row
        property string text
        property string detail
        property bool current
        property bool available: true
        signal clicked

        height: 26
        radius: 8
        opacity: available ? 1 : 0.45
        color: current ? Theme.primaryContainer
            : rowMouse.containsMouse ? Theme.surfaceContainerHigh : "transparent"

        ThemedText {
            anchors.left: parent.left
            anchors.leftMargin: 8
            anchors.right: detailText.left
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            elide: Text.ElideRight
            text: row.text
            color: row.current ? Theme.backgroundText : Theme.surfaceText
        }

        ThemedText {
            id: detailText
            anchors.right: parent.right
            anchors.rightMargin: 8
            anchors.verticalCenter: parent.verticalCenter
            text: row.detail
            color: row.current ? Theme.backgroundText : Theme.surfaceVariantText
        }

        MouseArea {
            id: rowMouse
            anchors.fill: parent
            enabled: row.available
            hoverEnabled: true
            onClicked: row.clicked()
        }
    }

    // Mute button, slanted volume slider, percentage, device list
    component AudioSection: Column {
        id: section

        property string title
        property bool isSink
        property PwNode node
        property string glyph
        property string mutedGlyph
        property var unavailable: ({})
        property bool expanded: false
        signal toggleRequested

        readonly property bool muted: node?.audio?.muted ?? false
        readonly property real volume: node?.audio?.volume ?? 0
        // Unplugged devices last
        readonly property var devices: Pipewire.nodes.values
            .filter(n => n.audio && !n.isStream && n.isSink === section.isSink)
            .sort((a, b) => isAvailable(b) - isAvailable(a))

        function isAvailable(n: PwNode): bool {
            const p = n.properties ?? {};
            return !unavailable[p["device.id"] + ":" + p["card.profile.device"]];
        }

        // Words every device name starts with (the sound card), dropped from the rows.
        readonly property int sharedWords: {
            const names = devices.map(n => fullName(n).split(" "));
            if (names.length < 2)
                return 0;
            let i = 0;
            while (names.every(w => i < w.length - 1 && w[i] === names[0][i]))
                i++;
            return i;
        }

        function fullName(n: PwNode): string {
            return n.description || n.nickname || n.name;
        }

        function shortName(n: PwNode): string {
            return fullName(n).split(" ").slice(sharedWords).join(" ").replace(/ \(Stereo\)$/, "");
        }

        function setVolume(v: real): void {
            if (node?.audio)
                node.audio.volume = Math.max(0, Math.min(1, v));
        }

        spacing: 8

        // The list is folded by default, so name the current device here
        SectionTitle {
            width: section.width
            title: section.title
            detail: section.node ? section.shortName(section.node) : ""
        }

        Item {
            width: section.width
            height: 24

            IconButton {
                id: muteButton
                width: 30
                glyph: section.muted ? section.mutedGlyph : section.glyph
                highlighted: section.muted
                highlightColor: Theme.error
                highlightText: Theme.primaryText
                onClicked: if (section.node?.audio) section.node.audio.muted = !section.node.audio.muted
            }

            Item {
                id: track
                // Slants spill offset/2 past each side
                x: muteButton.width + 10 + 4
                width: parent.width - x - percent.width - 10 - 4 - arrowButton.width - 6
                height: parent.height

                readonly property real fill: track.width * Math.max(0, Math.min(1, section.volume))

                Slant {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width
                    height: 10
                    offset: 8
                    color: Theme.surfaceContainerHigh
                }

                Slant {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: track.fill > 0
                    width: track.fill
                    height: 10
                    offset: 8
                    color: section.muted ? Theme.outline : Theme.primaryContainer
                }

                Slant {
                    anchors.verticalCenter: parent.verticalCenter
                    x: track.fill - width / 2
                    width: 6
                    height: 20
                    offset: 8
                    color: section.muted ? Theme.outline : Theme.primary
                }

                MouseArea {
                    anchors.fill: parent
                    onPressed: mouse => section.setVolume(mouse.x / width)
                    onPositionChanged: mouse => section.setVolume(mouse.x / width)
                    onWheel: wheel => section.setVolume(section.volume + (wheel.angleDelta.y > 0 ? 0.05 : -0.05))
                }
            }

            ThemedText {
                id: percent
                anchors.right: arrowButton.left
                anchors.rightMargin: 6
                anchors.verticalCenter: parent.verticalCenter
                width: 34
                horizontalAlignment: Text.AlignRight
                text: Math.round(section.volume * 100) + "%"
                color: section.muted ? Theme.surfaceVariantText : Theme.surfaceText
            }

            ExpandButton {
                id: arrowButton
                anchors.right: parent.right
                expanded: section.expanded
                onClicked: section.toggleRequested()
            }
        }

        FoldList {
            id: deviceFold
            width: section.width
            expanded: section.expanded
            model: section.devices
            emptyText: "No devices"

            // Keep the current device in view
            readonly property int currentDevice: section.devices.indexOf(section.node)
            function showCurrent(): void {
                if (currentDevice >= 0)
                    view.positionViewAtIndex(currentDevice, ListView.Contain);
            }
            onCurrentDeviceChanged: showCurrent()
            onVisibleChanged: if (visible) showCurrent()

            delegate: ListRow {
                required property PwNode modelData
                width: ListView.view.width
                text: section.shortName(modelData)
                // WirePlumber won't switch to a device with nothing plugged in
                available: section.isAvailable(modelData)
                detail: available ? "" : "unplugged"
                current: modelData === section.node
                onClicked: {
                    if (section.isSink)
                        Pipewire.preferredDefaultAudioSink = modelData;
                    else
                        Pipewire.preferredDefaultAudioSource = modelData;
                }
            }
        }
    }
}
