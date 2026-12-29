import QtQuick
import Quickshell
import Quickshell.Wayland
import "../common"

Scope {
    id: background
    required property var screen

    PanelWindow {
        screen: background.screen
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        
        // The theme's background colour when there's no wallpaper
        color: Theme.backgroundImage ? "transparent" : Colors.background
        aboveWindows: false
        exclusionMode: ExclusionMode.Ignore
        Image {
            anchors.fill: parent
            visible: Theme.backgroundImage !== ""
            source: visible ? Qt.resolvedUrl(Theme.backgroundImage) : ""
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
    }
}