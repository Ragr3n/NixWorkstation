import QtQuick
import Quickshell
import Quickshell.Wayland
import "../common"

Scope {
    id: background
    required property var screen

    PanelWindow {
        screen: background.screen
        // Anchor or size to cover the entire screen/output
        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        
        // Ensure it sits below normal windows if your compositor supports layers
        // (Depends on layer-shell exclusion/layer settings)
        color: "transparent"
        aboveWindows: false
        exclusionMode: ExclusionMode.Ignore
        Image {
            anchors.fill: parent
            source: Qt.resolvedUrl(Theme.backgroundImage)
            fillMode: Image.PreserveAspectCrop
            asynchronous: true
        }
    }
}