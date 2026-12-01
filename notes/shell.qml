import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland
import Quickshell.Hyprland

// Notes as its own Quickshell program.  Started and toggled by the
// hypr-bits launcher:  hypr-bits notes   (qs -p <this folder> ipc call notes toggle)
//
// The note hangs in the top-right corner, under your bar (the bar's space is
// left free) -- or, opened from a bar button with  hypr-bits notes at <x>,
// under that button.  Escape or a click anywhere else puts it away; what you wrote
// stays.
ShellRoot {
    PanelWindow {
        id: win

        property bool open: false

        // where the note hangs: "right" or "left" (top corner), or "center"
        readonly property string corner: "right"
        // a bar button's x (middle, screen coordinates) to hang under; -1 = corner
        property real anchorX: -1
        // the screen you're on when it opens (picked while closed, so it never jumps)
        property var onScreen: null
        screen: onScreen
        function show() {
            const m = Hyprland.focusedMonitor
            onScreen = m ? (Quickshell.screens.find((s) => s.name === m.name) || null) : null
            open = true
        }

        anchors {
            top: true
            bottom: true
            left: true
            right: true
        }
        color: "transparent"
        exclusiveZone: 0
        visible: open
        WlrLayershell.layer: WlrLayer.Top
        WlrLayershell.namespace: "hypr-bits-notes"
        WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

        onOpenChanged: if (open) Theme.refresh()

        // a click outside the note puts it away
        MouseArea {
            anchors.fill: parent
            onClicked: win.open = false
        }

        Notes {
            id: notes
            visible: win.open
            y: win.corner === "center" ? (parent.height - height) / 2 : 16
            x: win.anchorX >= 0 ? Math.max(8, Math.min(parent.width - width - 8, win.anchorX - width / 2))
                : win.corner === "left" ? 8
                : win.corner === "center" ? (parent.width - width) / 2
                : parent.width - width - 8
            onCloseRequested: win.open = false
        }
    }

    IpcHandler {
        target: "notes"

        function toggle(): void {
            win.anchorX = -1
            if (win.open) win.open = false; else win.show()
        }

        // from a bar button: open under it (x = its middle), or close
        function toggleAt(x: real): void {
            win.anchorX = x
            if (win.open) win.open = false; else win.show()
        }

        function open(): void {
            win.anchorX = -1
            win.show()
        }

        function close(): void {
            win.open = false
        }
    }
}
