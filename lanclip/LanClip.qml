import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Wayland

// LanClip: send text to your other computer's clipboard, or get its, over SSH.
// The work is done by the `lanclip` command (bin/lanclip); this is the box.
//
// Opens with this computer's clipboard text in it, selected: Enter sends it
// as it is, typing replaces it.  Shift+Enter is a new line, Ctrl+G gets the
// other computer's clipboard (into the box and this clipboard), Esc closes.
PanelWindow {
    id: win

    // the command doing the work (install.sh puts it here)
    readonly property string lanclip: (Quickshell.env("HOME") || "") + "/.local/bin/lanclip"

    property bool open: false
    property string target: ""          // the other computer, from `lanclip host`
    property string status: ""          // "" shows the key hints
    property bool failed: false

    function toggle() {
        open ? close() : show()
    }

    function show() {
        Theme.refresh()
        status = ""
        open = true
        hostQuery.running = true
        localPaste.running = true       // fills the box when it answers
        input.forceActiveFocus()
    }

    function close() {
        open = false
        input.text = ""
    }

    function say(text, bad) {
        status = text
        failed = bad
        statusClear.restart()
    }

    function send() {
        if (input.text === "" || sender.running)
            return
        say("Sending…", false)
        sender.running = true
    }

    function get() {
        if (getter.running)
            return
        say("Getting…", false)
        getter.running = true
    }

    function problem(err) {
        if (/no other computer set/i.test(err))
            return "Set the other computer first:  lanclip host user@address"
        if (/timed out|no route|unreachable|refused|could not resolve/i.test(err))
            return (target || "The other computer") + " isn't reachable (asleep, or a new address?)"
        if (/permission denied/i.test(err))
            return "SSH login refused: is this computer's key on " + (target || "the other one") + "?"
        if (/no wayland session/i.test(err))
            return "Nobody is logged in on " + (target || "the other computer")
        return err.trim().split("\n").pop() || "Didn't work"
    }

    implicitWidth: 520
    implicitHeight: card.height
    color: "transparent"
    exclusiveZone: 0
    visible: open
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "hypr-bits-lanclip"
    WlrLayershell.keyboardFocus: open ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

    Process {
        id: hostQuery
        command: [win.lanclip, "host"]
        stdout: StdioCollector {
            onStreamFinished: win.target = text.trim().replace(/^.*@/, "")   // "user@laptop" -> "laptop"
        }
    }

    // this computer's clipboard, to start with
    Process {
        id: localPaste
        command: ["wl-paste", "-n", "-t", "text"]
        stdout: StdioCollector {
            onStreamFinished: {
                if (win.open && input.text === "" && text !== "") {
                    input.text = text
                    input.selectAll()
                }
            }
        }
    }

    // box -> other clipboard (on stdin, so the text never shows in a command line)
    Process {
        id: sender
        command: [win.lanclip, "send", "-"]
        stdinEnabled: true
        stderr: StdioCollector { id: sendErr }
        onStarted: {
            write(input.text)
            stdinEnabled = false
        }
        onExited: code => {
            stdinEnabled = true
            if (code === 0) {
                win.say("Sent to " + (win.target || "the other computer"), false)
                closeSoon.restart()
            } else {
                win.say(win.problem(sendErr.text), true)
            }
        }
    }

    // other clipboard -> box and this clipboard
    Process {
        id: getter
        command: [win.lanclip, "get", "-"]
        stdout: StdioCollector { id: got }
        stderr: StdioCollector { id: getErr }
        onExited: code => {
            if (code === 0 && got.text !== "") {
                input.text = got.text
                input.selectAll()
                Quickshell.execDetached(["sh", "-c", "printf %s \"$1\" | wl-copy", "sh", got.text])
                win.say("Got " + (win.target || "the other computer") + "'s clipboard, copied here too", false)
            } else if (code === 0) {
                win.say((win.target || "The other computer") + "'s clipboard is empty", true)
            } else {
                win.say(win.problem(getErr.text), true)
            }
        }
    }

    Timer {
        id: statusClear
        interval: 5000
        onTriggered: if (!sender.running && !getter.running) win.status = ""
    }

    Timer {
        id: closeSoon
        interval: 700
        onTriggered: win.close()
    }

    Rectangle {
        id: card

        width: parent.width
        height: field.height + 64
        radius: 5
        color: Theme.bgDark

        Rectangle {
            id: field

            x: 14
            y: 18
            width: parent.width - 28
            height: Math.min(Math.max(40, input.contentHeight + 20), 260)
            radius: 3
            color: Theme.alpha(Theme.light ? "#000000" : Theme.fgBright, 0.08)

            Flickable {
                id: flick
                anchors.fill: parent
                anchors.margins: 10
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                contentWidth: width
                contentHeight: input.contentHeight
                clip: true
                boundsBehavior: Flickable.StopAtBounds

                // keep the cursor in view while typing
                function follow(r) {
                    if (r.y < contentY)
                        contentY = r.y
                    else if (r.y + r.height > contentY + height)
                        contentY = r.y + r.height - height
                }

                TextEdit {
                    id: input
                    width: flick.width
                    wrapMode: TextEdit.Wrap
                    color: Theme.fgBright
                    selectionColor: Theme.alpha(Theme.accent, 0.4)
                    selectByMouse: true
                    font.family: Theme.font
                    font.pixelSize: 14
                    focus: win.open
                    onCursorRectangleChanged: flick.follow(cursorRectangle)

                    // steady cursor, no blinking
                    cursorDelegate: Rectangle {
                        width: 1.5
                        color: Theme.fgBright
                        visible: input.activeFocus
                    }

                    Keys.onPressed: e => {
                        if (e.key === Qt.Key_Escape) {
                            win.close()
                        } else if ((e.key === Qt.Key_Return || e.key === Qt.Key_Enter)
                                   && !(e.modifiers & Qt.ShiftModifier)) {
                            win.send()
                        } else if (e.key === Qt.Key_G && (e.modifiers & Qt.ControlModifier)) {
                            win.get()
                        } else {
                            return
                        }
                        e.accepted = true
                    }

                    Text {
                        renderType: Text.NativeRendering
                        visible: input.text === ""
                        text: "Text for " + (win.target || "the other computer")
                        color: Theme.dim
                        font: input.font
                    }
                }
            }
        }

        // hints, or what just happened
        Text {
            anchors.left: field.left
            anchors.leftMargin: 2
            anchors.right: buttons.left
            anchors.verticalCenter: buttons.verticalCenter
            renderType: Text.NativeRendering
            elide: Text.ElideRight
            text: win.status !== "" ? win.status : "Enter send  ·  Ctrl+G get  ·  Shift+Enter new line"
            color: win.failed && win.status !== "" ? Theme.alert : Theme.dim
            font.family: Theme.font
            font.pixelSize: 12
        }

        Row {
            id: buttons
            anchors.right: field.right
            anchors.rightMargin: -6
            anchors.top: field.bottom
            anchors.topMargin: 6
            spacing: 2

            Repeater {
                model: [
                    { glyph: 0xf01da, act: "get" },     // download: get the other clipboard
                    { glyph: 0xf048a, act: "send" }     // send
                ]

                Rectangle {
                    required property var modelData
                    width: 30
                    height: 30
                    radius: 15
                    color: ma.containsMouse ? Theme.alpha(Theme.accent, 0.18) : "transparent"

                    Text {
                        anchors.centerIn: parent
                        renderType: Text.NativeRendering
                        text: Theme.g(parent.modelData.glyph)
                        color: ma.containsMouse ? Theme.accent : Theme.dim
                        font.family: Theme.font
                        font.pixelSize: 17
                    }

                    MouseArea {
                        id: ma
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: parent.modelData.act === "get" ? win.get() : win.send()
                    }
                }
            }
        }
    }
}
