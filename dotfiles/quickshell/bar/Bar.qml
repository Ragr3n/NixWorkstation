import Quickshell
import Quickshell.Wayland
import QtQuick
import "../common"

PanelWindow {
    id: bar
    anchors {
        top: true
        left: true
        right: true
    }
    implicitHeight: Theme.barHeight
    color: "transparent"
    // Take the keyboard only while a Wi-Fi password is being typed in the clock menu
    WlrLayershell.keyboardFocus: clock.wantsKeyboard ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    Workspaces {
        anchors.left: parent.left
        anchors.leftMargin: Theme.barEndInsetLeft
        screen: bar.screen
    }
    Clock {
        id: clock
        anchors.horizontalCenter: parent.horizontalCenter
    }
    Battery {
        anchors.right: parent.right
        anchors.rightMargin: Theme.barEndInsetRight
    }
}
