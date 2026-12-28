pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io

Singleton {
    id: root
    // Colours are in Colors.qml, which the colour theme writes (modules/colors).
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

    // Generic names, which fontconfig resolves to the fonts set in workstation.theme
    // (modules/theme). The glyphs need that monospace font to be a Nerd Font.
    readonly property string fontFamily: "sans-serif"
    readonly property string iconFont: "monospace"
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

    // The theme's wallpaper (`theme <name>`), from dotfiles/quickshell/wallpapers/,
    // which git ignores. Empty when the theme has none or its file is missing.
    readonly property string backgroundImage: Colors.wallpaper ?? ""
}
