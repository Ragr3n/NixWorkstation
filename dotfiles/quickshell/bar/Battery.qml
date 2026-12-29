import QtQuick
import Quickshell.Services.UPower
import "../common"

Row {
    id: root
    readonly property int charging: UPower.displayDevice?.state // 1 charging, 2 discharging
    readonly property real percent: (UPower.displayDevice?.percentage ?? 0) * 100
    readonly property int filled: Math.min(10, Math.floor(percent / 10) + 1)
    readonly property color fillColor: charging == 1 ? Theme.primaryContainer : percent < 20 ? Theme.error : percent < 40 ? Theme.warning : Theme.primaryContainer
    
    // Leans like the bar's slants; the padding cancels their offset/2 spill.
    readonly property real slantOffset: Theme.barSlantOffset
    rightPadding: slantOffset / 2

    Repeater {
        model: 10

        Slant {
            required property int index
            offset: root.slantOffset
            height: Theme.barSlantHeight

            lean: -1
            color: index < root.filled ? root.fillColor : Theme.surface
        }
    }
}
