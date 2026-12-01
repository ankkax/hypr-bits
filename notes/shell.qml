import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// Notes as its own Quickshell program.  Started and toggled by the
// hypr-bits launcher:  hypr-bits notes   (qs -p <this folder> ipc call notes toggle)
//
// The note hangs in the top-right corner, under your bar (the bar's space is
// left free).  Escape or a click anywhere else puts it away; what you wrote
// stays.
ShellRoot {
    PanelWindow {
        id: win

        property bool open: false

        // where the note hangs: "right" or "left" (top corner), or "center"
        readonly property string corner: "right"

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
            x: win.corner === "left" ? 8
                : win.corner === "center" ? (parent.width - width) / 2
                : parent.width - width - 8
            onCloseRequested: win.open = false
        }
    }

    IpcHandler {
        target: "notes"

        function toggle(): void {
            win.open = !win.open
        }

        function open(): void {
            win.open = true
        }

        function close(): void {
            win.open = false
        }
    }
}
