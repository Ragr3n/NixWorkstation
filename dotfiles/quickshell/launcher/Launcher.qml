import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import "../common"

PanelWindow {
    id: root
    property int rowHeight: 55
    property string activeQuery: ""
    property string selectedLabel: ""
    readonly property string urlPattern: "^(https?://)?(localhost|([a-z0-9-]+\\.)+[a-z]{2,})(:\\d+)?(/\\S*)?$"

    // Each result is { label, icon, run }.
    readonly property var results: {
        const q = activeQuery.trim();
        const needle = q.toLowerCase();
        const apps = DesktopEntries.applications.values
            .filter(e => !e.noDisplay && e.name.toLowerCase().includes(needle))
            .sort((a, b) => a.name.localeCompare(b.name))
            .map(e => ({ label: e.name, icon: e.icon, run: () => root.launch(e) }));
        if (q === "")
            return apps;
        const isUrl = new RegExp(urlPattern, "i").test(q);
        const url = isUrl ? (/^https?:\/\//i.test(q) ? q : "https://" + q)
                          : "https://www.google.com/search?q=" + encodeURIComponent(q);
        apps.push({ label: isUrl ? "Visit " + url : "Search "+ q + " in Google", icon: "applications-internet",
                    run: () => Quickshell.execDetached(["xdg-open", url]) });
        return apps;
    }

    function launch(entry): void {
        if (entry.runInTerminal)
            Quickshell.execDetached(["kitty"].concat(entry.command));
        else
            entry.execute();
    }

    function activate(r): void {
        visible = false;
        r.run();
    }

    anchors {
        top: true
        bottom: true
        left: true
        right: true
    }
    visible: false
    exclusionMode: ExclusionMode.Ignore
    color: "transparent"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.OnDemand
    WlrLayershell.namespace: "quickshell-launcher"

    onVisibleChanged: if (visible) {
        activeQuery = "";
        field.text = "";
        list.currentIndex = 0;
        selectedLabel = results.length > 0 ? results[0].label : "";
        field.forceActiveFocus();
    }

    IpcHandler {
        target: "launcher"
        function toggle(): void { root.visible = !root.visible; }
    }

    Rectangle {
        anchors.fill: parent
        color: Qt.rgba(Theme.background.r, Theme.background.g, Theme.background.b, 0.5)

        MouseArea {
            anchors.fill: parent
            onClicked: root.visible = false
        }
    }

    Rectangle {
        width: 480
        anchors.verticalCenter: parent.verticalCenter
        height: rowHeight*5
        color: "transparent"
        MouseArea { anchors.fill: parent }
        clip: true
        Rectangle {
            id: searchBox
            visible: false
            height: 0
            color: "transparent"
            
            TextInput {
                id: field
                color: "transparent"
                clip: true
                visible: false
                Keys.onEscapePressed: root.visible = false
                Keys.onUpPressed: list.decrementCurrentIndex()
                Keys.onDownPressed: list.incrementCurrentIndex()
                onTextChanged: {
                    const query = text.trim();
                    if (query === root.activeQuery)
                        return;
                    const previousLabel = root.selectedLabel;
                    root.activeQuery = query;
                    const matchingIndex = root.results.findIndex(result => result.label === previousLabel);
                    list.currentIndex = matchingIndex >= 0 ? matchingIndex : 0;
                    root.selectedLabel = root.results.length > 0
                        ? root.results[list.currentIndex].label
                        : "";
                }
                onAccepted: if (list.currentIndex >= 0 && list.currentIndex < root.results.length)
                    root.activate(root.results[list.currentIndex])
            }
        }

        ListView {
            id: list
            anchors.top: parent.top
            anchors.topMargin: rowHeight*2 + (-rowHeight * currentIndex)
            Behavior on anchors.topMargin {
                NumberAnimation {
                    duration: 100
                    easing.type: Easing.InOutQuad
                }
            }
            height: list.contentHeight
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: 12
            anchors.rightMargin: 12
            anchors.horizontalCenter: parent.horizontalCenter
            clip: true
            model: root.results
            currentIndex: 0
            highlightMoveDuration: 0
            spacing: 0
            onCurrentIndexChanged: root.selectedLabel = currentItem ? currentItem.modelData.label : ""
            delegate: Rectangle {
                id: row

                required property var modelData
                required property int index
                // width: list.width
                readonly property int distance: Math.abs(row.index - list.currentIndex)
                // Full inset on selected, half on neighbours, none further away.
                readonly property real inset: distance === 0 ? 1 : distance === 1 ? 0.5 : 0
                width: list.width - inset * rowHeight / 1.2
                Behavior on width {
                    NumberAnimation {
                        duration: 100
                        easing.type: Easing.InOutQuad
                    }
                }
                anchors.right: parent.right
                height: rowHeight
                color: "transparent"

                Row {
                    anchors.fill: parent
                    
                    spacing: 12
                    
                    RoundedRect {
                        id: icon
                        anchors.verticalCenter: parent.verticalCenter
                        width:  65 * 5
                        height: rowHeight * 0.866
                        color:  row.ListView.isCurrentItem ? Theme.primary : Theme.surface
                        borderColor: Theme.primaryContainer
                        borderWidth: Theme.windowBorder
                        //strokeWidth: 3
                        //fillColor: "transparent"
                        // Window-sized corners, leaning at the bar's slant angle
                        radiusY: Theme.windowRadius
                        radiusX: Theme.windowRadius * Theme.barSlantSlope
                        roundingPower: Theme.windowRoundingPower
                        Image {
                            id: image
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 35
                            width: rowHeight/2
                            height: rowHeight/2
                            source: Quickshell.iconPath(row.modelData.icon, true)
                        }
                        ThemedText {
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: image.right
                            anchors.leftMargin: 12
                            text: row.modelData.label
                            color: row.ListView.isCurrentItem ? Theme.primaryText : Theme.surfaceText 
                            font.pixelSize: 14
                            font.bold: false
                        }
                    }

                    // Rectangle {
                    //     anchors.left: icon.right 
                    //     anchors.right: parent.right
                    //     height: parent.height
                    //     color: "transparent"
                    //     ThemedText {
                    //         anchors.verticalCenter: parent.verticalCenter
                    //         anchors.left: parent.left
                    //         anchors.leftMargin: 12
                    //         text: row.modelData.label
                    //         color: Theme.surfaceText
                    //         font.pixelSize: 14
                    //         font.bold: false
                    //     }
                    // }

                }

                MouseArea {
                    anchors.fill: parent
                    onClicked: root.activate(row.modelData)
                }
            }
        }
    }
}
