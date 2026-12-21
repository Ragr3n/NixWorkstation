import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import "../common"

Row {
    id: root
    spacing: -11
    height: parent.height
    property bool calendarOpen: false
    property bool calendarPinned: false
    property date displayedMonth: new Date()
    // 0 = collapsed into the clock pill, 1 = fully expanded menu
    property real progress: calendarOpen ? 1 : 0
    Behavior on progress {
        NumberAnimation { duration: 300; easing.type: Easing.OutCubic }
    }
    // Part of the clock pill that is on screen (its top half sits above the bar)
    readonly property real clockVisibleHeight: body.y + body.height
    // True while a Wi-Fi password is being typed. Bar.qml then takes the keyboard, which
    // Hyprland passes on to this menu popup where ControlPanel's password field is.
    readonly property bool wantsKeyboard: panel.pendingNetwork !== null

    function toggleCalendar(): void {
        calendarPinned = !calendarPinned;
        calendarOpen = calendarPinned || clockHover.hovered || calendarHover.hovered;
        closeTimer.stop();
    }

    function changeMonth(offset: int): void {
        displayedMonth = new Date(displayedMonth.getFullYear(), displayedMonth.getMonth() + offset, 1);
    }

    SystemClock {
        id: clock
        precision: SystemClock.Minutes
    }
    RoundedRect {
        id: body
        width: label.implicitWidth + 3 * Theme.partWidth
        height: Theme.partHeight * 2 + 1
        color: Theme.surface
        // Same lean as the bar's slants: the corner goes partHeight down but only
        // barSlantOffset across
        radiusX: Theme.barSlantOffset
        radiusY: Theme.partHeight
        borderColor: Theme.primaryContainer
        borderWidth: Theme.windowBorder
        roundingPower: 1
        anchors.top: parent.top
        anchors.topMargin: -Theme.partHeight

        ThemedText {
            id: label
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 5
            text: Qt.formatDateTime(clock.date, "hh:mm")
            color: Theme.surfaceText
        }

        HoverHandler {
            id: clockHover
            onHoveredChanged: {
                if (hovered) {
                    root.calendarOpen = true;
                    closeTimer.stop();
                } else {
                    closeTimer.restart();
                }
            }
        }
    }

    Timer {
        id: closeTimer
        interval: 250
        onTriggered: if (!clockHover.hovered && !calendarHover.hovered && !root.calendarPinned
                         && !trayMenu.visible && !root.wantsKeyboard)
            root.calendarOpen = false
    }

    // Opens tray item menus. Unlike item.display() it reports whether the menu is
    // open, so closeTimer keeps the expanded clock open while a menu is showing.
    // Lives here, not inside the popup, so closeTimer can reach its id.
    QsMenuAnchor {
        id: trayMenu
        anchor.edges: Edges.Bottom
        anchor.gravity: Edges.Bottom
        anchor.margins.top: 4
        onVisibleChanged: if (!visible) closeTimer.restart()
    }

    Shortcut {
        sequence: "Meta+C"
        context: Qt.ApplicationShortcut
        onActivated: root.toggleCalendar()
    }

    IpcHandler {
        target: "calendar"
        function toggle(): void { root.toggleCalendar(); }
    }

    PopupWindow {
        id: calendarPopup
        // Anchored to the top of the bar, centered on the clock, so the popup sits
        // exactly over the clock pill. anchor.item keeps it in place if the bar moves.
        anchor.item: root
        anchor.rect.x: root.width / 2
        // -1 cancels the 1px the zero-height anchor rect adds below the point
        anchor.rect.y: -1
        // Without this Hyprland slides the popup 4px down off the screen edge
        anchor.adjustment: PopupAdjustment.None
        anchor.edges: Edges.Bottom
        anchor.gravity: Edges.Bottom
        // Always mapped: when closed it is a copy of the clock pill, so opening only
        // resizes an existing surface and Hyprland's popup fade-in never plays
        visible: true
        implicitWidth: 300 + audioWidth
        // Room for the tallest the menu gets; the unused part is transparent and click-through
        implicitHeight: root.clockVisibleHeight + 500
        readonly property int audioWidth: 310
        // Open height follows the content, so it grows when a device list unfolds
        readonly property real menuHeight: root.clockVisibleHeight + 6 + contentRow.height + 14
        color: "transparent"
        // Only the animated shape takes input, so the transparent rest stays click-through
        mask: Region { item: bg }

        function lerp(a: real, b: real): real {
            return a + (b - a) * root.progress;
        }

        // Stays in the same spot as the bar clock's label for the whole animation
        ThemedText {
            id: popupTime
            z: 1
            x: (parent.width - width) / 2
            y: body.y + label.y
            text: label.text
            color: Theme.surfaceText
        }

        // System tray beside the time; fades in with the rest of the menu
        Row {
            id: tray
            z: 1
            x: popupTime.x + popupTime.width + 20
            y: popupTime.y + (popupTime.height - 16) / 2
            width: parent.width - x - 14
            clip: true
            spacing: 12
            opacity: reveal.opacity
            visible: opacity > 0

            Repeater {
                model: SystemTray.items

                IconImage {
                    id: trayIcon
                    required property SystemTrayItem modelData
                    implicitSize: 16
                    source: modelData.icon

                    MouseArea {
                        anchors.fill: parent
                        acceptedButtons: Qt.LeftButton | Qt.MiddleButton | Qt.RightButton
                        onClicked: mouse => {
                            const item = trayIcon.modelData;
                            if (mouse.button === Qt.MiddleButton) {
                                item.secondaryActivate();
                            } else if (mouse.button === Qt.RightButton || item.onlyMenu) {
                                if (item.hasMenu) {
                                    trayMenu.menu = item.menu;
                                    trayMenu.anchor.item = trayIcon;
                                    trayMenu.open();
                                }
                            } else {
                                item.activate();
                            }
                        }
                    }
                }
            }
        }

        HoverHandler {
            id: calendarHover
            onHoveredChanged: {
                // The closed popup covers the clock pill, so hovering "the clock" lands here
                if (hovered) {
                    root.calendarOpen = true;
                    closeTimer.stop();
                } else {
                    closeTimer.restart();
                }
            }
        }

        // Grows from the clock pill's shape to the full menu. Its top edge is pushed up
        // by its radius, so the top corners sit off-screen like the clock pill's.
        RoundedRect {
            id: bg
            anchors.horizontalCenter: parent.horizontalCenter
            y: -radiusY
            width: calendarPopup.lerp(body.width, parent.width)
            height: calendarPopup.lerp(root.clockVisibleHeight, calendarPopup.menuHeight) + radiusY
            radiusX: calendarPopup.lerp(body.radiusX, Theme.windowRadius)
            radiusY: calendarPopup.lerp(body.radiusY, Theme.windowRadius)
            // Blend from the clock pill's colour to the menu's
            color: Qt.rgba(calendarPopup.lerp(Theme.surface.r, Theme.background.r),
                           calendarPopup.lerp(Theme.surface.g, Theme.background.g),
                           calendarPopup.lerp(Theme.surface.b, Theme.background.b), 1)
            borderColor: Theme.primaryContainer
            borderWidth: Theme.windowBorder
            roundingPower: calendarPopup.lerp(body.roundingPower, Theme.windowRoundingPower)
        }

        // Clips the full-size content to the growing shape, then fades it in
        Item {
            id: reveal
            x: bg.x
            width: bg.width
            height: bg.y + bg.height
            clip: true
            opacity: Math.max(0, root.progress * 2 - 1)

            Row {
                id: contentRow
                x: -reveal.x + 14
                y: root.clockVisibleHeight + 6
                width: calendarPopup.width - 28
                spacing: 20

            Column {
                width: 300 - 28
                id: calendarColumn
                spacing: 8

                Row {
                    width: parent.width
                    height: 34
                    spacing: 6

                    Rectangle {
                        width: 34
                        height: parent.height
                        radius: 8
                        color: Theme.surfaceContainerHigh
                        ThemedText {
                            anchors.centerIn: parent
                            text: "<"
                            color: Theme.surfaceText
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.changeMonth(-1)
                        }
                    }

                    ThemedText {
                        width: parent.width - 80
                        height: parent.height
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                        text: Qt.formatDate(root.displayedMonth, "MMMM yyyy")
                        color: Theme.backgroundText
                        font.bold: true
                    }

                    Rectangle {
                        width: 34
                        height: parent.height
                        radius: 8
                        color: Theme.surfaceContainerHigh
                        ThemedText {
                            anchors.centerIn: parent
                            text: ">"
                            color: Theme.surfaceText
                        }
                        MouseArea {
                            anchors.fill: parent
                            onClicked: root.changeMonth(1)
                        }
                    }
                }

                Row {
                    width: parent.width
                    height: 24
                    Repeater {
                        model: ["M", "T", "W", "T", "F", "S", "S"]
                        ThemedText {
                            required property string modelData
                            width: parent.width / 7
                            height: parent.height
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                            text: modelData
                            color: Theme.surfaceVariantText
                            font.bold: true
                        }
                    }
                }

                Grid {
                    id: calendarGrid
                    width: parent.width
                    columns: 7
                    // cellWidth: width / 7
                    // cellHeight: 34

                    Repeater {
                        model: 42
                        delegate: Rectangle {
                            required property int index
                            readonly property date cellDate: {
                                const firstDay = new Date(root.displayedMonth.getFullYear(), root.displayedMonth.getMonth(), 1);
                                const mondayOffset = (firstDay.getDay() + 6) % 7;
                                return new Date(firstDay.getFullYear(), firstDay.getMonth(), index - mondayOffset + 1);
                            }
                            readonly property bool inDisplayedMonth: cellDate.getMonth() === root.displayedMonth.getMonth()
                            readonly property bool isToday: Qt.formatDate(cellDate, "yyyy-MM-dd") === Qt.formatDate(clock.date, "yyyy-MM-dd")
                            // width: calendarGrid.cellWidth
                            // height: calendarGrid.cellHeight
                            width: parent.width / 7
                            height: 34
                            radius: 8
                            color: isToday ? Theme.primary : "transparent"

                            ThemedText {
                                anchors.centerIn: parent
                                text: parent.cellDate.getDate()
                                color: parent.isToday ? Theme.primaryText
                                    : parent.inDisplayedMonth ? Theme.backgroundText : Theme.surfaceVariantText
                            }
                        }
                    }
                }
            }

            Rectangle {
                width: 1
                height: Math.max(calendarColumn.height, panel.height)
                color: Theme.outline
            }

            ControlPanel {
                id: panel
                // audioWidth minus the divider, the two 20px gaps around it and 8px extra right padding
                width: calendarPopup.audioWidth - 49
                active: root.calendarOpen
            }
            }
        }
    }
}
