pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Singleton {
    id: root
    // base16 default-dark placeholder until colors come from Nix
    readonly property color surface: "#21232b"
    readonly property color surfaceText: "#c8ccd4"
    readonly property color surfaceVariant: "#2c2f3a"
    readonly property color surfaceVariantText: "#a3a8b7"
    readonly property color background: "#21232b"
    readonly property color backgroundText: "#c8ccd4"
    readonly property color outline: "#4b4e5a"
    readonly property color surfaceContainer: "#282a36"
    readonly property color surfaceContainerHigh: "#2c2f3a"
    readonly property color surfaceContainerHighest: "#44475a"
    readonly property color primary: "#f46930"
    readonly property color secondary: "#4ec9b0"
    readonly property color primaryText: "#21232b"
    readonly property color primaryContainer: "#bc6e4a"
    readonly property color surfaceTint: "#f46930"
    readonly property color error: "#e25252"
    readonly property color warning: "#f46930"

    readonly property int partHeight: 23
    readonly property int partWidth: 24
    readonly property int fontSize: 13

    readonly property string fontFamily: "sans-serif"
    readonly property string iconFont: "OpenDyslexicM Nerd Font Mono"
    readonly property int iconSize: 14

    // Window border and outer gap as Hyprland draws them, so shell surfaces can match app
    // windows. Read from hyprctl at startup and again whenever Hyprland reloads its config;
    // these defaults show until the answer arrives.
    property int windowBorder: 1
    property int windowRounding: 20
    property real windowRoundingPower: 1
    // gaps_out per side. A tiled window's border starts this far from the screen edge (or
    // from a bar's reserved space), so a surface whose border is drawn inside it uses these
    // as its margins.
    property int windowGapTop: 6
    property int windowGapRight: 6
    property int windowGapBottom: 6
    property int windowGapLeft: 6
    // Radius to give RoundedRect so its corner matches a Hyprland window's. Hyprland's
    // corner is `rounding` big only at power 2; it scales with the power, so it is half
    // as big at power 1 and 1.5x at power 3 (measured from screenshots on Hyprland 0.57).
    // This is for the border's outer edge, which is what shell surfaces line up with: Hyprland
    // grows the outer corner by the border width, minus a correction below power 2.
    readonly property real windowRadius: (windowRounding + windowBorder
        - windowBorder * (Math.SQRT2 - 1) * Math.max(2 - windowRoundingPower, 0)) * windowRoundingPower / 2

    readonly property int barHeight: 25
    readonly property int barSlantHeight: partHeight
    // How far the bar's slants lean sideways over their height. Leaning exactly as far as a
    // window's corner cut is long means the outermost slant's top corner sits on the window's
    // outer edge and its bottom corner straight above where the corner cut starts.
    readonly property real barSlantOffset: windowRadius
    // Sideways lean per pixel down, for giving other shapes the bar's slant angle
    readonly property real barSlantSlope: barSlantOffset / barSlantHeight
    // The bar's end widgets sit as far from the screen edge as the windows' outer edge
    readonly property real barEndInsetLeft: windowGapLeft
    readonly property real barEndInsetRight: windowGapRight

    // `qs ipc call theme refresh` re-reads Hyprland's settings, e.g. after a `hyprctl` change
    // that doesn't reload the config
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

    readonly property string backgroundImage: "/home/robin/Code/NixFlake/config/wallpapers/a_car_on_a_road_with_orange_clouds_in_the_sky.jpg"
}
