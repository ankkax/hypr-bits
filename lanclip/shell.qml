import QtQuick
import Quickshell
import Quickshell.Io

// LanClip as its own Quickshell program.  Started and toggled by the
// hypr-bits launcher:  hypr-bits lanclip   (qs -p <this folder> ipc call lanclip toggle)
ShellRoot {
    LanClip {
        id: lanclip
    }

    IpcHandler {
        target: "lanclip"

        function toggle(): void {
            lanclip.toggle()
        }

        function open(): void {
            lanclip.show()
        }

        function close(): void {
            lanclip.close()
        }
    }
}
