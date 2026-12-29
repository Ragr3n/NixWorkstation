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

    // `quickshell ipc call shell reload`, which `theme` runs after writing
    // common/Colors.qml. Quickshell doesn't notice the file changing: its
    // config is reached through a symlink in the Nix store, and `theme`
    // replaces the file rather than editing it.
    IpcHandler {
        target: "shell"
        function reload(): void {
            Quickshell.reload(false);
        }
    }
}
