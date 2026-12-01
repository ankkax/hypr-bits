import QtQuick
import Quickshell
import Quickshell.Io

// Sketch as its own Quickshell program.  Started and toggled by the
// hypr-bits launcher:  hypr-bits sketch   (qs -p <this folder> ipc call sketch toggle)
ShellRoot {
    Sketch {
        id: sketch
    }

    IpcHandler {
        target: "sketch"

        function toggle(): void {
            sketch.toggle()
        }

        function open(): void {
            sketch.open = true
        }

        function close(): void {
            sketch.open = false
        }
    }
}
