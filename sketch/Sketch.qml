import QtQuick
import Quickshell
import Quickshell.Io

// Sketch: a drawing box for quick mock-ups (hypr-bits sketch).
// A normal window (Super+drag moves it, Super+Q closes it); the window rule in
// hyprland/hypr-bits.lua floats it with no border, so it is just a rounded box.
// The toolbar only fades in while the pointer is near the bottom edge; drag its
// empty space to move the window, the bottom-right corner to resize it.
// Tools: pen, line, box (rounded rectangle, outline or filled), eraser.
// Ctrl+Z undo, Ctrl+S saves a PNG to ~/Pictures/Sketches, Ctrl+C copies the
// picture to the clipboard (paste it into a chat), Escape hides it
// (the drawing stays until Clear or a shell reload).
FloatingWindow {
    id: win

    property bool open: false
    property string tool: "pen"
    property color ink: Theme.accent
    property real size: 4
    property bool fill: false
    property bool paper: false            // light background instead of Tokyo Night
    property var strokes: []
    property var current: null
    property string saved: ""
    property string note: ""            // the toast text

    readonly property color background: paper ? "#e1e2e7" : Theme.bg
    readonly property string saveDir: Quickshell.env("HOME") + "/Pictures/Sketches"
    readonly property bool barShown: (topHover.hovered || barHover.hovered) && !current

    readonly property var palette: Theme.palette
    readonly property var tools: [
        { id: "pen", icon: 0xf03eb, tip: "Pen" },
        { id: "line", icon: 0x2571, tip: "Line" },
        { id: "box", icon: 0x25a2, tip: "Box" },
        { id: "eraser", icon: 0xf01fe, tip: "Eraser" }
    ]

    title: "Sketch"
    implicitWidth: 1100
    implicitHeight: 720
    color: "transparent"
    visible: false

    function toggle() {
        open = !open
    }

    onOpenChanged: {
        if (open)
            Theme.refresh()
        visible = open
        if (open)
            box.forceActiveFocus()
    }
    // closed by the compositor (Super+Q): the drawing stays for next time
    onVisibleChanged: {
        if (!visible)
            open = false
    }

    function undo() {
        if (strokes.length > 0) {
            strokes = strokes.slice(0, -1)
            canvas.requestPaint()
        }
    }

    function clear() {
        strokes = []
        canvas.requestPaint()
    }

    function save() {
        const d = new Date()
        const pad = n => String(n).padStart(2, "0")
        win.saved = win.saveDir + "/sketch-" + d.getFullYear() + "-" + pad(d.getMonth() + 1) + "-"
            + pad(d.getDate()) + "-" + pad(d.getHours()) + pad(d.getMinutes()) + pad(d.getSeconds()) + ".png"
        mkdir.running = true
    }

    // the folder has to exist before Canvas.save can write into it
    Process {
        id: mkdir
        command: ["mkdir", "-p", win.saveDir]
        onExited: {
            canvas.save(win.saved)
            win.note = "Saved " + win.saved.replace(Quickshell.env("HOME"), "~")
            toast.restart()
        }
    }

    // copy the picture to the clipboard as a PNG (through a temp file)
    function copy() {
        const tmp = (Quickshell.env("XDG_RUNTIME_DIR") || "/tmp") + "/sketch-clipboard.png"
        if (!canvas.save(tmp)) {
            note = "Copy failed"
            toast.restart()
            return
        }
        clip.command = ["sh", "-c", "wl-copy --type image/png < \"$1\"", "sh", tmp]
        clip.running = true
    }

    Process {
        id: clip
        onExited: code => {
            win.note = code === 0 ? "Copied to clipboard" : "Copy failed"
            toast.restart()
        }
    }

    onPaperChanged: canvas.requestPaint()

    Rectangle {
        id: box
        anchors.fill: parent
        radius: 12
        color: win.background
        border.width: 1
        border.color: Theme.alpha(Theme.dim, 0.45)
        focus: true

        Keys.onPressed: event => {
            if (event.key === Qt.Key_Escape) {
                win.open = false
            } else if (event.modifiers & Qt.ControlModifier && event.key === Qt.Key_Z) {
                win.undo()
            } else if (event.modifiers & Qt.ControlModifier && event.key === Qt.Key_C) {
                win.copy()
            } else if (event.modifiers & Qt.ControlModifier && event.key === Qt.Key_S) {
                win.save()
            } else {
                return
            }
            event.accepted = true
        }

        Canvas {
            id: canvas
            anchors.fill: parent

            function drawStroke(ctx, s) {
                ctx.strokeStyle = s.tool === "eraser" ? win.background : s.color
                ctx.fillStyle = s.color
                ctx.lineWidth = s.tool === "eraser" ? s.size * 4 : s.size
                ctx.lineCap = "round"
                ctx.lineJoin = "round"
                const p = s.points
                if (p.length === 0)
                    return
                if (s.tool === "box") {
                    if (p.length < 2)
                        return
                    const x = Math.min(p[0].x, p[1].x), y = Math.min(p[0].y, p[1].y)
                    const w = Math.abs(p[1].x - p[0].x), h = Math.abs(p[1].y - p[0].y)
                    const r = Math.min(12, w / 2, h / 2)
                    ctx.beginPath()
                    ctx.roundedRect(x, y, w, h, r, r)
                    if (s.fill)
                        ctx.fill()
                    else
                        ctx.stroke()
                    return
                }
                ctx.beginPath()
                ctx.moveTo(p[0].x, p[0].y)
                if (p.length === 1)
                    ctx.lineTo(p[0].x + 0.1, p[0].y)   // a dot
                for (let i = 1; i < p.length; i++)
                    ctx.lineTo(p[i].x, p[i].y)
                ctx.stroke()
            }

            onPaint: {
                const ctx = getContext("2d")
                ctx.reset()
                // keep the drawing inside the rounded corners
                ctx.beginPath()
                ctx.roundedRect(1, 1, width - 2, height - 2, 11, 11)
                ctx.clip()
                ctx.fillStyle = win.background
                ctx.fillRect(0, 0, width, height)
                for (const s of win.strokes)
                    drawStroke(ctx, s)
                if (win.current)
                    drawStroke(ctx, win.current)
            }
            onWidthChanged: requestPaint()
            onHeightChanged: requestPaint()

            MouseArea {
                id: drawArea
                anchors.fill: parent
                hoverEnabled: true
                // the brush outline below stands in for the pointer
                cursorShape: Qt.BlankCursor

                onPressed: mouse => {
                    box.forceActiveFocus()
                    win.current = {
                        tool: win.tool, color: win.ink.toString(), size: win.size, fill: win.fill,
                        points: [{ x: mouse.x, y: mouse.y }]
                    }
                    canvas.requestPaint()
                }
                onPositionChanged: mouse => {
                    if (!win.current)
                        return
                    const pt = { x: mouse.x, y: mouse.y }
                    if (win.current.tool === "line" || win.current.tool === "box")
                        win.current.points = [win.current.points[0], pt]
                    else
                        win.current.points.push(pt)
                    canvas.requestPaint()
                }
                onReleased: {
                    if (win.current)
                        win.strokes = win.strokes.concat([win.current])
                    win.current = null
                    canvas.requestPaint()
                }
            }
        }

        // pointer over the canvas: a circle the size of the brush, like a
        // paint program's brush cursor (dot in the middle for small sizes)
        Item {
            readonly property real d: Math.max(win.tool === "eraser" ? win.size * 4 : win.size, 6)
            x: drawArea.mouseX - d / 2
            y: drawArea.mouseY - d / 2
            width: d
            height: d
            visible: drawArea.containsMouse && !win.barShown

            Rectangle {
                anchors.fill: parent
                radius: width / 2
                color: win.tool === "eraser" ? Theme.alpha(Theme.fg, 0.08) : "transparent"
                border.width: 1.5
                border.color: win.tool === "eraser" ? Theme.fg : win.ink
            }

            Rectangle {
                anchors.centerIn: parent
                width: 2
                height: 2
                radius: 1
                color: win.paper ? "#1a1b26" : Theme.fgBright
            }
        }

        // the strip along the bottom edge that brings the toolbar up
        Item {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            height: 40
            HoverHandler {
                id: topHover
            }
        }

        // toolbar: faint, only while hovered
        Rectangle {
            id: bar
            x: 8
            y: parent.height - height - 8
            width: parent.width - 40          // room for the resize grip
            height: groups.implicitHeight + 12
            radius: 9
            color: Theme.alpha(Theme.bg, 0.82)
            border.width: 1
            border.color: Theme.alpha(Theme.dim, 0.35)
            opacity: win.barShown ? 0.9 : 0
            enabled: opacity > 0
            visible: opacity > 0
            Behavior on opacity {
                NumberAnimation { duration: 160 }
            }

            HoverHandler {
                id: barHover
            }

            // empty toolbar space moves the window (the compositor does the drag)
            MouseArea {
                anchors.fill: parent
                cursorShape: Qt.OpenHandCursor
                onPressed: Window.window.startSystemMove()
            }

            // button groups; they wrap onto a second line in a narrow box
            Flow {
                id: groups
                x: 8
                y: 6
                width: parent.width - 16
                spacing: 18

                Row {
                    spacing: 4

                    Repeater {
                        model: win.tools

                        ToolButton {
                            required property var modelData
                            label: Theme.g(modelData.icon)
                            active: win.tool === modelData.id
                            onClicked: win.tool = modelData.id
                        }
                    }

                    ToolButton {
                        label: Theme.g(0xf0266)    // fill boxes
                        active: win.fill
                        onClicked: win.fill = !win.fill
                    }
                }

                Row {
                    spacing: 4
                    height: 26

                    Repeater {
                        model: win.palette

                        Rectangle {
                            required property string modelData
                            readonly property bool picked: Qt.colorEqual(win.ink, modelData) && win.tool !== "eraser"
                            y: 3
                            width: 20
                            height: 20
                            radius: 10
                            color: modelData
                            border.width: picked ? 2 : 1
                            border.color: picked ? Theme.fgBright : Theme.alpha(Theme.dim, 0.8)

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    win.ink = parent.modelData
                                    if (win.tool === "eraser")
                                        win.tool = "pen"
                                }
                            }
                        }
                    }
                }

                Row {
                    spacing: 4

                    Repeater {
                        model: [2, 4, 8, 16]

                        Rectangle {
                            required property int modelData
                            width: 26
                            height: 26
                            color: "transparent"

                            Rectangle {
                                anchors.centerIn: parent
                                width: Math.min(parent.modelData + 2, 16)
                                height: width
                                radius: width / 2
                                color: win.size === parent.modelData ? Theme.accent : Theme.dim
                            }

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: win.size = parent.modelData
                            }
                        }
                    }
                }

                Row {
                    spacing: 4

                    ToolButton {
                        label: Theme.g(win.paper ? 0xf0594 : 0xf0599)    // dark / light paper
                        onClicked: win.paper = !win.paper
                    }
                    ToolButton {
                        label: Theme.g(0xf054c)
                        onClicked: win.undo()
                    }
                    ToolButton {
                        label: Theme.g(0xf01b4)    // clear
                        onClicked: win.clear()
                    }
                    ToolButton {
                        label: Theme.g(0xf018f)    // copy to clipboard
                        onClicked: win.copy()
                    }
                    ToolButton {
                        label: Theme.g(0xf0193)    // save PNG
                        onClicked: win.save()
                    }
                    ToolButton {
                        label: Theme.g(0xf0156)    // hide
                        onClicked: win.open = false
                    }
                }
            }
        }

        // resize grip, bottom-right corner (shows on hover)
        Item {
            id: grip
            anchors.right: parent.right
            anchors.bottom: parent.bottom
            width: 22
            height: 22

            HoverHandler {
                id: gripHover
            }

            Text {
                anchors.centerIn: parent
                renderType: Text.NativeRendering
                text: "◢"
                color: Theme.dim
                font.pixelSize: 12
                opacity: gripHover.hovered || gripArea.pressed ? 0.8 : 0
                Behavior on opacity {
                    NumberAnimation { duration: 160 }
                }
            }

            MouseArea {
                id: gripArea
                anchors.fill: parent
                cursorShape: Qt.SizeFDiagCursor
                onPressed: Window.window.startSystemResize(Qt.RightEdge | Qt.BottomEdge)
            }
        }

        // "Saved" note, top right
        Rectangle {
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.margins: 14
            width: toastText.implicitWidth + 24
            height: 30
            radius: 8
            color: Theme.alpha(Theme.bg, 0.9)
            border.width: 1
            border.color: Theme.alpha(Theme.accent, 0.5)
            opacity: toast.running ? 1 : 0
            Behavior on opacity {
                NumberAnimation { duration: 200 }
            }

            Text {
                id: toastText
                anchors.centerIn: parent
                renderType: Text.NativeRendering
                text: win.note
                color: Theme.fg
                font.family: Theme.font
                font.pixelSize: 13
            }

            Timer {
                id: toast
                interval: 2500
            }
        }
    }

    // icon only, no background: accent when selected, brighter on hover
    component ToolButton: Item {
        id: btn
        property string label
        property bool active: false
        signal clicked

        width: 28
        height: 26

        Text {
            anchors.centerIn: parent
            renderType: Text.NativeRendering
            text: btn.label
            color: btn.active ? Theme.accent : (btnArea.containsMouse ? Theme.fgBright : Theme.dim)
            font.family: Theme.font
            font.pixelSize: 18
        }

        MouseArea {
            id: btnArea
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: btn.clicked()
        }
    }
}
