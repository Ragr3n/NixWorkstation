//@ pragma UseQApplication
import Quickshell
import Quickshell.Io
import "bar"
import "background"
import "launcher"
import "notifications"

ShellRoot {
    Variants {
        model: Quickshell.screens

        Bar {
            required property var modelData
            screen: modelData
        }
    }
    Variants {
        model: Quickshell.screens

        Background {
            required property var modelData
            screen: modelData
        }
    }
    Launcher {}
    Notifications {}

    // `theme` reloads Quickshell with this; it doesn't notice file changes here.
    IpcHandler {
        target: "shell"
        function reload(): void {
            Quickshell.reload(false);
        }
    }
}
