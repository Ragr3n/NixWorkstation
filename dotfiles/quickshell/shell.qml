//@ pragma UseQApplication
import Quickshell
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

}
