import QtQuick
import Quickshell
import Quickshell.Hyprland
import "../common"

Row {
    id: root

    required property var screen
    readonly property var monitor: Hyprland.monitorFor(screen)

    // Lean as far as a window's corner cut is long (see Theme.barSlantOffset).
    // The padding cancels the slants spilling offset/2 past the row; Bar.qml places the row.
    readonly property real slantOffset: Theme.barSlantOffset
    leftPadding: slantOffset / 2

    Repeater {
        model: 10

        Slant {
            id: cell
            offset: root.slantOffset
            height: Theme.barSlantHeight
            required property int index
            readonly property int wsId: index + 1
            readonly property var ws: Hyprland.workspaces.values.find(w => w.id === wsId)
            readonly property bool active: Hyprland.focusedWorkspace?.id === wsId
            readonly property bool hasWindows: ws !== undefined && ws.toplevels.values.length > 0
            readonly property var otherMonitor: active ? undefined : Hyprland.monitors.values.find(
                m => m !== root.monitor && m.activeWorkspace?.id === wsId)

            readonly property string arrow: {
                if (!otherMonitor || !root.monitor)
                    return "";
                const dx = otherMonitor.lastIpcObject.x - root.monitor.lastIpcObject.x;
                const dy = otherMonitor.lastIpcObject.y - root.monitor.lastIpcObject.y;
                if (Math.abs(dx) > Math.abs(dy))
                    return dx < 0 ? "<" : ">";
                return dy < 0 ? "^" : "v";
            }

            lean: 1
            color: active ? Theme.primary : hasWindows ? Theme.primaryContainer : Theme.surface
            Behavior on color { ColorAnimation { duration: 400 } }

            ThemedText {
                anchors.centerIn: parent
                text: cell.arrow
                color: Theme.primaryText
                font.pixelSize: Theme.fontSize
                font.bold: true
            }

            MouseArea {
                anchors.fill: parent
                onClicked: Hyprland.dispatch(`hl.dsp.focus({ workspace = "${cell.wsId}" })`)
                
            }
        }
    }
}
