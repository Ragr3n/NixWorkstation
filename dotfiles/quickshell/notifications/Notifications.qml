import QtQuick
import Quickshell
import Quickshell.Services.Notifications
import Quickshell.Wayland
import "../common"

// Notification daemon plus popups stacked in the top-right corner under the bar.
// Click a card to run its default action (or just dismiss it); hovering pauses the timeout.
Scope {
    id: root

    // Popups show for this long when the app doesn't ask for a timeout
    readonly property int defaultTimeout: 6000

    NotificationServer {
        id: server
        keepOnReload: true
        actionsSupported: true
        bodySupported: true
        imageSupported: true
        persistenceSupported: true
        onNotification: n => n.tracked = true
    }

    PanelWindow {
        anchors {
            top: true
            right: true
        }
        margins {
            top: Theme.windowGapTop
            right: Theme.windowGapRight
        }
        implicitWidth: 360
        implicitHeight: Math.max(1, list.implicitHeight)
        exclusiveZone: 0
        color: "transparent"
        // Always mapped: once hidden, the window came back blank when shown again.
        // With no cards it is 1px tall, and only the cards take clicks.
        visible: true
        mask: Region { item: list }
        WlrLayershell.layer: WlrLayer.Overlay
        WlrLayershell.namespace: "quickshell-notifications"

        Column {
            id: list
            width: parent.width
            spacing: 8

            Repeater {
                // Newest on top
                model: [...server.trackedNotifications.values].reverse()

                Item {
                    id: card

                    required property Notification modelData
                    readonly property bool critical: modelData.urgency === NotificationUrgency.Critical
                    readonly property var buttons: modelData.actions.filter(a => a.identifier !== "default")
                    readonly property var defaultAction: modelData.actions.find(a => a.identifier === "default") ?? null
                    readonly property string iconSource: {
                        const img = modelData.image;
                        if (img !== "")
                            return img;
                        const icon = modelData.appIcon;
                        if (icon === "")
                            return "";
                        return icon.startsWith("/") || icon.includes("://") ? icon : Quickshell.iconPath(icon, true);
                    }

                    width: list.width
                    height: content.implicitHeight + 24

                    // Slide in from the right
                    x: list.width
                    Component.onCompleted: x = 0
                    Behavior on x { NumberAnimation { duration: 250; easing.type: Easing.OutCubic } }

                    RoundedRect {
                        anchors.fill: parent
                        color: Theme.background
                        radius: Theme.windowRadius
                        borderColor: card.critical ? Theme.error : Theme.primaryContainer
                        borderWidth: Theme.windowBorder
                        roundingPower: Theme.windowRoundingPower
                    }

                    // Critical notifications stay until dismissed
                    Timer {
                        running: !card.critical && !cardHover.hovered && card.modelData.expireTimeout !== 0
                        interval: card.modelData.expireTimeout > 0 ? card.modelData.expireTimeout : root.defaultTimeout
                        onTriggered: card.modelData.expire()
                    }

                    HoverHandler { id: cardHover }

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.RightButton
                        onClicked: mouse => {
                            if (mouse.button === Qt.LeftButton && card.defaultAction)
                                card.defaultAction.invoke();
                            else
                                card.modelData.dismiss();
                        }
                    }

                    Row {
                        id: content
                        x: 12
                        y: 12
                        width: parent.width - 24
                        spacing: 12

                        Image {
                            id: icon
                            visible: card.iconSource !== "" && status !== Image.Error
                            width: 36
                            height: 36
                            source: card.iconSource
                            sourceSize: Qt.size(72, 72)
                            fillMode: Image.PreserveAspectFit
                            asynchronous: true
                        }

                        Column {
                            width: parent.width - (icon.visible ? icon.width + parent.spacing : 0)
                            spacing: 4

                            ThemedText {
                                width: parent.width
                                text: card.modelData.appName || "Notification"
                                color: Theme.surfaceVariantText
                                font.pixelSize: Theme.fontSize - 2
                                elide: Text.ElideRight
                            }

                            ThemedText {
                                width: parent.width
                                visible: text !== ""
                                text: card.modelData.summary
                                color: Theme.backgroundText
                                font.bold: true
                                elide: Text.ElideRight
                            }

                            ThemedText {
                                width: parent.width
                                visible: text !== ""
                                text: card.modelData.body
                                textFormat: Text.PlainText
                                color: Theme.surfaceText
                                wrapMode: Text.Wrap
                                maximumLineCount: 4
                                elide: Text.ElideRight
                            }

                            Flow {
                                width: parent.width
                                visible: card.buttons.length > 0
                                topPadding: 4
                                spacing: 6

                                Repeater {
                                    model: card.buttons

                                    Rectangle {
                                        required property NotificationAction modelData
                                        width: actionLabel.implicitWidth + 20
                                        height: 24
                                        radius: 8
                                        color: actionMouse.containsMouse ? Theme.surfaceContainerHighest : Theme.surfaceContainerHigh
                                        Behavior on color { ColorAnimation { duration: 150 } }

                                        ThemedText {
                                            id: actionLabel
                                            anchors.centerIn: parent
                                            text: parent.modelData.text
                                            color: Theme.surfaceText
                                        }

                                        MouseArea {
                                            id: actionMouse
                                            anchors.fill: parent
                                            hoverEnabled: true
                                            onClicked: parent.modelData.invoke()
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
