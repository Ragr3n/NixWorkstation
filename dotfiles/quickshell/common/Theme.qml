pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Singleton {
    id: root
    // Colors.qml is written by `theme`.
    readonly property color surface: Colors.surface
    readonly property color surfaceText: Colors.surfaceText
    readonly property color surfaceVariant: Colors.surfaceVariant
    readonly property color surfaceVariantText: Colors.surfaceVariantText
    readonly property color background: Colors.background
    readonly property color backgroundText: Colors.backgroundText
    readonly property color outline: Colors.outline
    readonly property color surfaceContainer: Colors.surfaceContainer
    readonly property color surfaceContainerHigh: Colors.surfaceContainerHigh
    readonly property color surfaceContainerHighest: Colors.surfaceContainerHighest
    readonly property color primary: Colors.primary
    readonly property color secondary: Colors.secondary
    readonly property color primaryText: Colors.primaryText
    readonly property color primaryContainer: Colors.primaryContainer
    readonly property color surfaceTint: Colors.surfaceTint
    readonly property color error: Colors.error
    readonly property color warning: Colors.warning

    readonly property int partHeight: 23
    readonly property int partWidth: 24
    readonly property int fontSize: 13

    // fontconfig resolves these to workstation.theme's fonts; the glyphs need a Nerd Font.
    readonly property string fontFamily: "sans-serif"
    readonly property string iconFont: "monospace"
    readonly property int iconSize: 14

    // Hyprland's border and gaps, read from hyprctl at startup and on config reload.
    property int windowBorder: 1
    property int windowRounding: 20
    property real windowRoundingPower: 1
    // gaps_out per side: where a tiled window's border starts
    property int windowGapTop: 6
    property int windowGapRight: 6
    property int windowGapBottom: 6
    property int windowGapLeft: 6
    // RoundedRect radius matching a Hyprland window's outer corner, which scales with
    // rounding_power (half at 1, 1.5x at 3; measured on 0.57).
    readonly property real windowRadius: (windowRounding + windowBorder
        - windowBorder * (Math.SQRT2 - 1) * Math.max(2 - windowRoundingPower, 0)) * windowRoundingPower / 2

    readonly property int barHeight: 25
    readonly property int barSlantHeight: partHeight
    // The slants lean as far as a window's corner cut is long, so they line up with it.
    readonly property real barSlantOffset: windowRadius
    // Sideways lean per pixel down
    readonly property real barSlantSlope: barSlantOffset / barSlantHeight
    // End widgets sit as far from the edge as the windows' outer edge
    readonly property real barEndInsetLeft: windowGapLeft
    readonly property real barEndInsetRight: windowGapRight

    // `qs ipc call theme refresh` re-reads Hyprland's settings
    IpcHandler {
        target: "theme"
        function refresh(): void { hyprOptions.running = true; }
    }

    Process {
        id: hyprOptions
        running: true
        command: ["sh", "-c", "for o in general:border_size general:gaps_out decoration:rounding decoration:rounding_power; do hyprctl getoption -j $o; done"]
        stdout: StdioCollector {
            onStreamFinished: {
                for (const line of text.split("\n").filter(l => l.trim() !== "")) {
                    const o = JSON.parse(line);
                    if (o.option === "general:border_size") {
                        root.windowBorder = o.int;
                    } else if (o.option === "general:gaps_out") {
                        // "top right bottom left", like CSS
                        const [t, r, b, l] = o.css.trim().split(/\s+/).map(Number);
                        root.windowGapTop = t;
                        root.windowGapRight = r ?? t;
                        root.windowGapBottom = b ?? t;
                        root.windowGapLeft = l ?? r ?? t;
                    } else if (o.option === "decoration:rounding") {
                        root.windowRounding = o.int;
                    } else if (o.option === "decoration:rounding_power") {
                        root.windowRoundingPower = o.float;
                    }
                }
            }
        }
    }

    Connections {
        target: Hyprland
        function onRawEvent(event): void {
            if (event.name === "configreloaded")
                hyprOptions.running = true;
        }
    }

    // The theme's wallpaper; empty when there's none.
    readonly property string backgroundImage: Colors.wallpaper ?? ""
}
