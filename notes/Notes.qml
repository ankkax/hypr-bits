import QtQuick
import QtQuick.Shapes
import QtQuick.Effects
import Quickshell
import Quickshell.Io

// Notes: a sticky note lying on the desk (hypr-bits notes).  Butter-yellow paper with a
// light-to-shade gradient and a faint grain, the bottom-right corner bending
// back behind it, a strip of washi tape holding it, and a shadow that is tight where the
// note is stuck (top) and soft where the paper lifts (bottom).  Pages are
// flipped with the controls that show on hover; everything is saved as you
// type to ~/.local/state/hypr-bits/notes.json.
Item {
    id: note

    // Escape or a click on the saved slip: the window should close
    signal closeRequested()

    width: 392
    height: 470

    // handwriting fonts (Google Fonts) in order of preference, each with the
    // sizes that make them look alike (Caveat runs small); the serif is the
    // fallback that is always there.  The Aa menu picks among the installed
    // ones; the choice is saved with the notes.
    readonly property var handFonts: [
        { family: "Caveat", text: 28, title: 25 },
        { family: "Patrick Hand", text: 22, title: 20 },
        { family: "Kalam", text: 21, title: 19 },
        { family: "Gochi Hand", text: 23, title: 21 },
        { family: "Shadows Into Light", text: 23, title: 21 },
        { family: "Noto Serif", text: 20, title: 18 }
    ]
    readonly property var installedFonts: {
        const have = Qt.fontFamilies()
        return handFonts.filter((f) => have.indexOf(f.family) >= 0)
    }
    property string chosenFont: ""
    readonly property var handFont: installedFonts.find((f) => f.family === chosenFont)
        || installedFonts[0] || handFonts[handFonts.length - 1]
    property bool fontMenuOpen: false
    onHoveredChanged: if (!hovered) { fontMenuOpen = false; calOpen = false }

    // ---- calendar (the day switcher) ----
    property bool calOpen: false
    property date calMonth: new Date()      // any day of the month shown
    function toggleCal() {
        fontMenuOpen = false
        if (!calOpen)
            calMonth = dates[page] ? parseIso(dates[page]) : new Date()
        calOpen = !calOpen
    }
    function shiftMonth(n) {
        calMonth = new Date(calMonth.getFullYear(), calMonth.getMonth() + n, 1)
    }

    // the wheel flips pages; a touchpad's small steps add up to one notch
    property real wheelAcc: 0
    function wheel(dy) {
        wheelAcc += dy
        if (Math.abs(wheelAcc) < 120)
            return
        const n = wheelAcc > 0 ? -1 : 1
        wheelAcc = 0
        if (page + n >= 0 && page + n < pages.length)
            go(page + n)
    }

    function setFont(family) {
        chosenFont = family
        fontMenuOpen = false
        calOpen = false
        saveSoon.restart()
        edit.forceActiveFocus()
    }
    readonly property string hand: handFont.family
    readonly property color ink: "#2b3550"
    readonly property color pencil: "#8f7b2e"
    readonly property int curl: 34          // size of the corner bending back
    readonly property int pad: 30           // writing margin
    readonly property bool hovered: hover.hovered

    HoverHandler { id: hover }

    // ---- data ---------------------------------------------------------------
    property var pages: [""]
    property var dates: [""]                 // each page's day, "YYYY-MM-DD"; "" = undated (older pages)
    property int page: 0
    property bool loaded: false

    // Daily notes: opening the note shows today's page (a fresh one the first
    // time each day; empty days aren't kept).  The scroll wheel flips pages,
    // the date in the header opens a calendar to go to any day -- also ahead,
    // to leave yourself a note for that day.
    function iso(d) {
        const p2 = (n) => (n < 10 ? "0" : "") + n
        return d.getFullYear() + "-" + p2(d.getMonth() + 1) + "-" + p2(d.getDate())
    }
    function parseIso(t) {
        const a = t.split("-")
        return new Date(+a[0], +a[1] - 1, +a[2])
    }
    function dayLabel(t) {
        if (t === "")
            return "Notes"
        const s = Qt.locale().toString(parseIso(t), "ddd d.M.")
        return s.charAt(0).toUpperCase() + s.slice(1)
    }

    function show(i) {
        page = Math.max(0, Math.min(i, pages.length - 1))
        edit.text = pages[page]
        edit.cursorPosition = edit.length
        flick.contentY = 0
        saveSoon.restart()
    }

    // go to a day's page (its first, if several), making an empty one in date order
    function goDate(t) {
        store()
        let i = dates.indexOf(t)
        if (i < 0) {
            i = 0
            while (i < dates.length && dates[i] <= t)
                i++
            const p = pages.slice(), d = dates.slice()
            p.splice(i, 0, "")
            d.splice(i, 0, t)
            pages = p
            dates = d
        }
        show(i)
    }

    // on open: drop empty pages of other days, then today's page
    function openToday() {
        store()
        const t = iso(new Date())
        const p = [], d = []
        for (let i = 0; i < pages.length; i++) {
            if (pages[i].trim() !== "" || dates[i] === t) {
                p.push(pages[i])
                d.push(dates[i])
            }
        }
        pages = p
        dates = d
        goDate(t)
    }

    FileView {
        id: file
        path: Theme.stateDir + "/notes.json"
        printErrors: false
        onLoaded: {
            try {
                const v = JSON.parse(text())
                if (Array.isArray(v.pages) && v.pages.length > 0) {
                    note.pages = v.pages
                    note.dates = Array.isArray(v.dates) && v.dates.length === v.pages.length
                        ? v.dates : v.pages.map(() => "")
                    note.page = Math.min(v.page || 0, v.pages.length - 1)
                }
                note.chosenFont = v.font || ""
            } catch (e) {}
            note.loaded = true
            edit.text = note.pages[note.page]
            if (note.visible)
                note.openToday()
        }
        onLoadFailed: {
            note.loaded = true
            edit.text = note.pages[note.page]
            if (note.visible)
                note.openToday()
        }
    }

    Timer {
        id: saveSoon
        interval: 400
        onTriggered: note.save()
    }

    function save() {
        if (!loaded)
            return
        file.setText(JSON.stringify({ page: page, font: chosenFont, pages: pages, dates: dates }, null, 1) + "\n")
    }

    function store() {
        if (pages[page] === edit.text)
            return
        const p = pages.slice()
        p[page] = edit.text
        pages = p
        saveSoon.restart()
    }

    function go(i) {
        store()
        show(i)
    }

    // ---- save the page as a file ----
    // ~/Documents/Notes/<date> <first line>.md; saving the same page again the
    // same day (same first line) updates that file
    readonly property string exportDir: (Quickshell.env("XDG_DOCUMENTS_DIR")
        || (Quickshell.env("HOME") + "/Documents")) + "/Notes"
    property string savedTo: ""

    function exportPage() {
        store()
        const text = edit.text
        if (text.trim() === "")
            return
        const first = text.trim().split("\n")[0]
        const title = first.replace(/[\/\\:*?"<>|\x00-\x1f]/g, "").replace(/\s+/g, " ").trim().slice(0, 48) || "Note"
        const date = dates[page] || iso(new Date())
        const path = exportDir + "/" + date + " " + title + ".md"
        exporter.path = path
        exporter.command = ["sh", "-c", 'mkdir -p "$1" && printf "%s\\n" "$3" > "$2"', "sh", exportDir, path, text]
        exporter.running = true
    }

    Process {
        id: exporter
        property string path: ""
        onExited: (code) => {
            note.savedTo = code === 0 ? exporter.path : ""
            savedToast.restart()
        }
    }

    function addPage() {
        store()
        const t = dates[page] || iso(new Date())
        let i = page + 1
        while (i < dates.length && dates[i] === t)
            i++
        const p = pages.slice(), d = dates.slice()
        p.splice(i, 0, "")
        d.splice(i, 0, t)
        pages = p
        dates = d
        show(i)
    }

    function deletePage() {
        let p = pages.slice(), d = dates.slice()
        p.splice(page, 1)
        d.splice(page, 1)
        if (p.length === 0) {
            p = [""]
            d = [iso(new Date())]
        }
        pages = p
        dates = d
        page = Math.min(page, p.length - 1)
        edit.text = pages[page]
        saveSoon.restart()
    }

    onVisibleChanged: {
        if (visible) {
            calOpen = false
            if (loaded)
                openToday()
            drop.restart()
            edit.forceActiveFocus()
            edit.cursorPosition = edit.length
            confirmDelete.stop()
        } else {
            fontMenuOpen = false
            calOpen = false
            store()
            saveSoon.stop()
            save()
        }
    }

    // swallow clicks so they do not reach the click-outside backdrop
    MouseArea {
        anchors.fill: parent
        onClicked: edit.forceActiveFocus()
    }

    // ---- everything below drops in together ------------------------------------
    Item {
        id: body
        anchors.fill: parent
        transformOrigin: Item.Top

        ParallelAnimation {
            id: drop
            NumberAnimation { target: body; property: "opacity"; from: 0; to: 1; duration: 180; easing.type: Easing.OutCubic }
            NumberAnimation { target: body; property: "scale"; from: 0.94; to: 1; duration: 340; easing.type: Easing.OutBack; easing.overshoot: 1.6 }
            NumberAnimation { target: body; property: "y"; from: -10; to: 0; duration: 340; easing.type: Easing.OutCubic }
        }

        // the paper's own rectangle inside the shadow margins
        readonly property real px: 14
        readonly property real py: 10
        readonly property real pw: width - 2 * px
        readonly property real ph: height - py - 26

        // ---- shadow: tight under the stuck top, wide and soft under the lifted
        // bottom and the bent-back corner ----
        Item {
            id: shadowSrc
            anchors.fill: parent
            visible: false
            layer.enabled: true
            Shape {
                anchors.fill: parent
                ShapePath {
                    strokeWidth: 0
                    strokeColor: "transparent"
                    fillColor: "black"
                    startX: body.px + 4; startY: body.py + 4
                    PathLine { x: body.px + body.pw - 4; y: body.py + 4 }
                    PathLine { x: body.px + body.pw + 4; y: body.py + body.ph - note.curl }
                    PathLine { x: body.px + body.pw - 2; y: body.py + body.ph + 8 }
                    PathLine { x: body.px + body.pw - note.curl; y: body.py + body.ph + 11 }
                    PathLine { x: body.px - 3; y: body.py + body.ph + 8 }
                }
            }
        }
        MultiEffect {
            source: shadowSrc
            anchors.fill: shadowSrc
            y: 4
            blurEnabled: true
            blurMax: 32
            blur: 1.0
            opacity: 0.6
        }

        // ---- the paper ----
        Item {
            id: paper
            x: body.px
            y: body.py
            width: body.pw
            height: body.ph

            readonly property real w: width
            readonly property real h: height
            readonly property real c: note.curl

            Shape {
                id: sheetShape
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer

                // the sheet, its bottom-right corner rounded where it bends back
                ShapePath {
                    strokeWidth: 0
                    strokeColor: "transparent"
                    fillGradient: LinearGradient {
                        x1: 0; y1: 0
                        x2: paper.w * 0.55; y2: paper.h
                        GradientStop { position: 0.0; color: "#fff8c4" }
                        GradientStop { position: 0.45; color: "#fdeea0" }
                        GradientStop { position: 1.0; color: "#f2d86c" }
                    }
                    startX: 3; startY: 0
                    PathLine { x: paper.w - 3; y: 0 }
                    PathQuad { x: paper.w; y: 3; controlX: paper.w; controlY: 0 }
                    PathLine { x: paper.w; y: paper.h - paper.c }
                    // the corner turning away: seen foreshortened, a soft round
                    PathQuad {
                        x: paper.w - paper.c; y: paper.h
                        controlX: paper.w - paper.c * 0.14; controlY: paper.h - paper.c * 0.14
                    }
                    // the lifted bottom edge sags a hair
                    PathQuad { x: 4; y: paper.h - 1; controlX: paper.w * 0.45; controlY: paper.h + 1.5 }
                    PathQuad { x: 0; y: paper.h - 4; controlX: 0; controlY: paper.h - 1 }
                    PathLine { x: 0; y: 3 }
                    PathQuad { x: 3; y: 0; controlX: 0; controlY: 0 }
                }

                // the corner bending back, away from the light: shade deepening
                // towards it (same outline as the sheet)
                ShapePath {
                    strokeWidth: 0
                    strokeColor: "transparent"
                    fillGradient: LinearGradient {
                        x1: paper.w - paper.c * 1.5; y1: paper.h - paper.c * 1.5
                        x2: paper.w - paper.c * 0.1; y2: paper.h - paper.c * 0.1
                        GradientStop { position: 0.0; color: Qt.rgba(0.5, 0.36, 0, 0.0) }
                        GradientStop { position: 0.6; color: Qt.rgba(0.5, 0.36, 0, 0.06) }
                        GradientStop { position: 1.0; color: Qt.rgba(0.45, 0.3, 0, 0.2) }
                    }
                    startX: 3; startY: 0
                    PathLine { x: paper.w - 3; y: 0 }
                    PathQuad { x: paper.w; y: 3; controlX: paper.w; controlY: 0 }
                    PathLine { x: paper.w; y: paper.h - paper.c }
                    PathQuad {
                        x: paper.w - paper.c; y: paper.h
                        controlX: paper.w - paper.c * 0.14; controlY: paper.h - paper.c * 0.14
                    }
                    PathQuad { x: 4; y: paper.h - 1; controlX: paper.w * 0.45; controlY: paper.h + 1.5 }
                    PathQuad { x: 0; y: paper.h - 4; controlX: 0; controlY: paper.h - 1 }
                    PathLine { x: 0; y: 3 }
                    PathQuad { x: 3; y: 0; controlX: 0; controlY: 0 }
                }
            }

            // light falling from the top-left, fading to shade at the bottom
            // where the paper lifts off the desk
            Rectangle {
                anchors.fill: parent
                anchors.bottomMargin: 2
                radius: 3
                gradient: Gradient {
                    GradientStop { position: 0.0; color: Qt.rgba(1, 1, 1, 0.22) }
                    GradientStop { position: 0.25; color: Qt.rgba(1, 1, 1, 0.0) }
                    GradientStop { position: 0.82; color: Qt.rgba(0.45, 0.3, 0, 0.0) }
                    GradientStop { position: 1.0; color: Qt.rgba(0.45, 0.3, 0, 0.07) }
                }
                layer.enabled: true
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: sheetMask
                }
            }
            // paper grain: faint fibres scattered once
            Canvas {
                anchors.fill: parent
                opacity: 0.5
                layer.enabled: true
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: sheetMask
                }
                onPaint: {
                    const g = getContext("2d")
                    g.reset()
                    let s = 7
                    const rnd = () => (s = (s * 16807) % 2147483647) / 2147483647
                    for (let i = 0; i < 1400; i++) {
                        const x = rnd() * width, y = rnd() * height
                        g.fillStyle = rnd() < 0.5 ? "rgba(120,90,10,0.07)" : "rgba(255,255,255,0.12)"
                        g.fillRect(x, y, 1 + rnd() * 1.5, 1)
                    }
                }
            }
            // mask: the sheet's outline, for the overlays above
            Item {
                id: sheetMask
                anchors.fill: parent
                visible: false
                layer.enabled: true
                Shape {
                    anchors.fill: parent
                    ShapePath {
                        strokeWidth: 0
                        strokeColor: "transparent"
                        fillColor: "white"
                        startX: 0; startY: 0
                        PathLine { x: paper.w; y: 0 }
                        PathLine { x: paper.w; y: paper.h - paper.c }
                        PathQuad {
                            x: paper.w - paper.c; y: paper.h
                            controlX: paper.w - paper.c * 0.14; controlY: paper.h - paper.c * 0.14
                        }
                        PathLine { x: 0; y: paper.h }
                    }
                }
            }

            // ---- header: title and (on hover) page controls ----
            Text {
                id: title
                x: note.pad
                y: 26
                text: note.dayLabel(note.dates[note.page] || "") + "  \u25BE"
                color: note.pencil
                font.family: note.hand
                font.pixelSize: note.handFont.title
                font.letterSpacing: 1
                opacity: titleArea.containsMouse || note.calOpen ? 1 : 0.85
                MouseArea {
                    id: titleArea
                    anchors.fill: parent
                    anchors.margins: -4
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: note.toggleCal()
                }
            }

            Row {
                anchors.right: parent.right
                anchors.rightMargin: note.pad - 8
                anchors.verticalCenter: title.verticalCenter
                spacing: 0
                opacity: note.hovered || note.fontMenuOpen ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 180 } }

                component PaperBtn: Rectangle {
                    id: pb
                    property alias glyph: pbText.text
                    property color tint: note.pencil
                    property bool off: false
                    property bool active: false
                    signal clicked()
                    width: 28
                    height: 28
                    radius: 14
                    color: pbArea.containsMouse && !off ? Qt.rgba(0.55, 0.42, 0.05, 0.12)
                        : active ? Qt.rgba(0.55, 0.42, 0.05, 0.16) : "transparent"
                    opacity: off ? 0.3 : 1
                    Behavior on color { ColorAnimation { duration: 120 } }
                    Text {
                        id: pbText
                        anchors.centerIn: parent
                        color: pb.tint
                        font.family: Theme.font
                        font.pixelSize: 13
                    }
                    MouseArea {
                        id: pbArea
                        anchors.fill: parent
                        hoverEnabled: true
                        enabled: !pb.off
                        cursorShape: Qt.PointingHandCursor
                        onClicked: pb.clicked()
                    }
                }

                // font menu (below)
                PaperBtn {
                    id: fontBtn
                    glyph: "Aa"
                    active: note.fontMenuOpen
                    onClicked: { note.calOpen = false; note.fontMenuOpen = !note.fontMenuOpen }
                }
                Item { width: 6; height: 1 }
                PaperBtn {
                    glyph: Theme.chevronLeft
                    off: note.page === 0
                    onClicked: note.go(note.page - 1)
                }
                PaperBtn {
                    glyph: Theme.chevronRight
                    off: note.page >= note.pages.length - 1
                    onClicked: note.go(note.page + 1)
                }
                PaperBtn {
                    glyph: "\u{f067}"
                    onClicked: note.addPage()
                }
                // save this page as a file in ~/Documents/Notes
                PaperBtn {
                    glyph: "\u{f0c7}"
                    off: edit.text.trim() === ""
                    onClicked: note.exportPage()
                }
                // delete: the first click arms it (red), the second deletes;
                // an empty page goes at once
                PaperBtn {
                    glyph: "\u{f1f8}"
                    tint: confirmDelete.running ? "#c0392b" : note.pencil
                    onClicked: {
                        if (confirmDelete.running || edit.text === "") {
                            confirmDelete.stop()
                            note.deletePage()
                        } else {
                            confirmDelete.start()
                        }
                    }
                }
            }

            Timer {
                id: confirmDelete
                interval: 2500
            }

            // ---- writing: soft fade where the text scrolls under the edges ----
            Item {
                id: fadeMask
                anchors.fill: flick
                visible: false
                layer.enabled: true
                Rectangle {
                    anchors.fill: parent
                    gradient: Gradient {
                        GradientStop { position: 0.0; color: flick.contentY > 1 ? "transparent" : "white" }
                        GradientStop { position: 0.08; color: "white" }
                        GradientStop { position: 0.92; color: "white" }
                        GradientStop {
                            position: 1.0
                            color: flick.contentY + flick.height < flick.contentHeight - 1 ? "transparent" : "white"
                        }
                    }
                }
            }
            Flickable {
                id: flick
                // only while the text overflows: the effect softens text a little
                layer.enabled: contentHeight > height + 1
                layer.effect: MultiEffect {
                    maskEnabled: true
                    maskSource: fadeMask
                    maskThresholdMin: 0.0
                    maskSpreadAtMin: 1.0
                }
                x: note.pad
                y: title.y + title.height + 14
                width: paper.w - 2 * note.pad
                // stops short of the bottom edge
                height: paper.h - y - 30
                contentWidth: width
                contentHeight: Math.max(height, edit.contentHeight + 8)
                boundsBehavior: Flickable.StopAtBounds

                // keep the cursor in view while typing
                function ensureVisible(r) {
                    if (contentY >= r.y)
                        contentY = r.y
                    else if (contentY + height <= r.y + r.height)
                        contentY = r.y + r.height - height
                }

                TextEdit {
                    id: edit
                    width: flick.width
                    wrapMode: TextEdit.Wrap
                    textFormat: TextEdit.PlainText
                    color: note.ink
                    selectionColor: Qt.rgba(0.95, 0.75, 0.2, 0.55)
                    selectedTextColor: note.ink
                    font.family: note.hand
                    font.pixelSize: note.handFont.text
                    cursorDelegate: Rectangle {
                        width: 2
                        color: note.ink
                        opacity: 0.7
                    }
                    onTextChanged: note.store()
                    onCursorRectangleChanged: flick.ensureVisible(cursorRectangle)
                    Keys.onEscapePressed: {
                        if (note.fontMenuOpen)
                            note.fontMenuOpen = false
                        else if (note.calOpen)
                            note.calOpen = false
                        else
                            note.closeRequested()
                    }

                    Text {
                        visible: edit.text === "" && edit.preeditText === ""
                        text: "Jot something down…"
                        color: note.pencil
                        opacity: 0.55
                        font: edit.font
                    }
                }

                // middle-click pastes the primary selection (the last text
                // highlighted anywhere) where you click, like in a terminal.
                // Only the middle button: other clicks pass to the text.
                MouseArea {
                    width: flick.width
                    height: flick.contentHeight
                    acceptedButtons: Qt.MiddleButton
                    cursorShape: Qt.IBeamCursor
                    onClicked: (m) => {
                        primaryPaste.at = edit.positionAt(m.x - edit.x, m.y - edit.y)
                        primaryPaste.running = true
                    }
                }
            }

            Process {
                id: primaryPaste
                property int at: 0
                command: ["wl-paste", "--primary", "--no-newline", "--type", "text"]
                stdout: StdioCollector {
                    onStreamFinished: {
                        const t = this.text
                        if (t === "")
                            return
                        const at = Math.min(primaryPaste.at, edit.length)
                        edit.insert(at, t)
                        edit.cursorPosition = at + t.length
                        edit.forceActiveFocus()
                    }
                }
            }

            // ---- "saved" slip after exporting; click to open the folder ----
            Timer {
                id: savedToast
                interval: 3500
            }
            Rectangle {
                id: toast
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 34
                width: Math.min(toastText.implicitWidth + 24, parent.width - 2 * note.pad)
                height: 28
                radius: 14
                color: Qt.rgba(0.55, 0.42, 0.05, 0.13)
                visible: opacity > 0
                opacity: savedToast.running ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 200 } }

                Text {
                    id: toastText
                    anchors.centerIn: parent
                    width: Math.min(implicitWidth, toast.parent.width - 2 * note.pad - 24)
                    elide: Text.ElideMiddle
                    text: note.savedTo !== ""
                        ? "\u{f00c}  Saved to " + note.exportDir.replace(Quickshell.env("HOME"), "~")
                        : "Couldn't save the note"
                    color: note.savedTo !== "" ? note.pencil : "#c0392b"
                    font.family: Theme.font
                    font.pixelSize: 11
                }
                MouseArea {
                    anchors.fill: parent
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        Quickshell.execDetached(["xdg-open", note.exportDir])
                        note.closeRequested()
                    }
                }
            }

            // ---- pages as dots, bottom centre ----
            Row {
                anchors.horizontalCenter: parent.horizontalCenter
                anchors.horizontalCenterOffset: 0
                anchors.bottom: parent.bottom
                anchors.bottomMargin: 16
                spacing: 7
                visible: note.pages.length > 1

                Repeater {
                    model: note.pages.length
                    Rectangle {
                        required property int index
                        width: 6
                        height: 6
                        radius: 3
                        color: note.pencil
                        opacity: index === note.page ? 0.85 : 0.28
                        Behavior on opacity { NumberAnimation { duration: 150 } }
                        MouseArea {
                            anchors.fill: parent
                            anchors.margins: -5
                            cursorShape: Qt.PointingHandCursor
                            onClicked: note.go(index)
                        }
                    }
                }
            }
        }

        // the scroll wheel flips pages; over a page longer than the note it
        // scrolls the text, and flips once that is at its end
        Item {
            anchors.fill: parent
            z: 5
            WheelHandler {
                target: null
                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                onWheel: (ev) => {
                    const dy = ev.angleDelta.y
                    const over = flick.contentHeight > flick.height + 1
                    if (over && !note.calOpen) {
                        const max = flick.contentHeight - flick.height
                        const atEnd = dy > 0 ? flick.contentY <= 0 : flick.contentY >= max
                        if (!atEnd) {
                            flick.contentY = Math.max(0, Math.min(max, flick.contentY - dy / 2))
                            note.wheelAcc = 0
                            return
                        }
                    }
                    if (note.calOpen)
                        note.shiftMonth(dy > 0 ? -1 : 1)
                    else
                        note.wheel(dy)
                }
            }
        }

        // ---- calendar: a slip under the date, to go to any day ----
        Item {
            id: cal
            z: 6
            x: body.px + note.pad - 10
            y: body.py + title.y + title.height + 4
            width: 7 * 34 + 16
            height: calCol.height + 16
            visible: opacity > 0
            opacity: note.calOpen ? 1 : 0
            scale: note.calOpen ? 1 : 0.96
            transformOrigin: Item.TopLeft
            Behavior on opacity { NumberAnimation { duration: 140 } }
            Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

            readonly property string todayIso: note.calOpen ? note.iso(new Date()) : ""
            readonly property string current: note.dates[note.page] || ""
            // days of the shown month that have something written
            readonly property var written: {
                const w = {}
                for (let i = 0; i < note.pages.length; i++)
                    if (note.dates[i] !== "" && note.pages[i].trim() !== "")
                        w[note.dates[i]] = true
                return w
            }
            // Monday-first grid of 6 weeks
            readonly property var cells: {
                const first = new Date(note.calMonth.getFullYear(), note.calMonth.getMonth(), 1)
                const start = new Date(first)
                start.setDate(1 - (first.getDay() + 6) % 7)
                const out = []
                for (let i = 0; i < 42; i++) {
                    const d = new Date(start)
                    d.setDate(start.getDate() + i)
                    out.push({ iso: note.iso(d), day: d.getDate(), inMonth: d.getMonth() === first.getMonth() })
                }
                return out
            }

            MouseArea { anchors.fill: parent }   // clicks stay on the slip

            Rectangle {
                anchors.fill: parent
                radius: 6
                gradient: Gradient {
                    GradientStop { position: 0; color: "#fffbe3" }
                    GradientStop { position: 1; color: "#fbf0bd" }
                }
                border.width: 1
                border.color: Qt.rgba(0.55, 0.42, 0.05, 0.18)
                layer.enabled: true
                layer.effect: MultiEffect {
                    shadowEnabled: true
                    shadowColor: "#000000"
                    shadowOpacity: 0.35
                    shadowBlur: 0.5
                    shadowVerticalOffset: 3
                }
            }

            Column {
                id: calCol
                x: 8
                y: 8
                spacing: 2

                Item {
                    width: 7 * 34
                    height: 30
                    Text {
                        anchors.centerIn: parent
                        text: {
                            const s = Qt.locale().standaloneMonthName(note.calMonth.getMonth())
                            return s.charAt(0).toUpperCase() + s.slice(1) + " " + note.calMonth.getFullYear()
                        }
                        color: note.ink
                        font.family: note.hand
                        font.pixelSize: note.handFont.title - 2
                    }
                    Repeater {
                        model: [-1, 1]
                        Text {
                            required property int modelData
                            x: modelData < 0 ? 4 : parent.width - width - 4
                            anchors.verticalCenter: parent.verticalCenter
                            text: modelData < 0 ? Theme.chevronLeft : Theme.chevronRight
                            color: note.pencil
                            font.family: Theme.font
                            font.pixelSize: 13
                            MouseArea {
                                anchors.fill: parent
                                anchors.margins: -8
                                cursorShape: Qt.PointingHandCursor
                                onClicked: note.shiftMonth(parent.modelData)
                            }
                        }
                    }
                }

                Row {
                    Repeater {
                        model: [1, 2, 3, 4, 5, 6, 0]
                        Text {
                            required property int modelData
                            width: 34
                            horizontalAlignment: Text.AlignHCenter
                            text: Qt.locale().dayName(modelData, Locale.ShortFormat).slice(0, 2)
                            color: note.pencil
                            opacity: 0.7
                            font.family: Theme.font
                            font.pixelSize: 11
                        }
                    }
                }

                Grid {
                    columns: 7
                    Repeater {
                        model: cal.cells
                        Item {
                            id: cell
                            required property var modelData
                            readonly property bool isCurrent: modelData.iso === cal.current
                            readonly property bool isToday: modelData.iso === cal.todayIso
                            width: 34
                            height: 28
                            Rectangle {
                                anchors.centerIn: parent
                                width: 26
                                height: 26
                                radius: 13
                                color: cell.isCurrent ? Qt.rgba(0.55, 0.42, 0.05, 0.22)
                                    : dayArea.containsMouse ? Qt.rgba(0.55, 0.42, 0.05, 0.12) : "transparent"
                                border.width: cell.isToday ? 1.5 : 0
                                border.color: note.pencil
                            }
                            Text {
                                anchors.centerIn: parent
                                text: cell.modelData.day
                                color: note.ink
                                opacity: cell.modelData.inMonth ? 1 : 0.35
                                font.family: Theme.font
                                font.pixelSize: 13
                                font.bold: cal.written[cell.modelData.iso] === true
                            }
                            // a dot under days with something written
                            Rectangle {
                                visible: cal.written[cell.modelData.iso] === true
                                anchors.horizontalCenter: parent.horizontalCenter
                                anchors.bottom: parent.bottom
                                anchors.bottomMargin: 2
                                width: 4
                                height: 4
                                radius: 2
                                color: note.pencil
                            }
                            MouseArea {
                                id: dayArea
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    note.calOpen = false
                                    note.goDate(cell.modelData.iso)
                                    edit.forceActiveFocus()
                                }
                            }
                        }
                    }
                }
            }
        }

        // ---- font menu: a small slip of paper under the Aa button ----
        Item {
            id: fontMenu
            // right-aligned under the header controls (the Aa button is their
            // first; the menu hangs down from their right edge)
            x: body.px + body.pw - (note.pad - 8) - width
            y: body.py + title.y + title.height + 4
            width: 210
            height: fontCol.height + 12
            visible: opacity > 0
            opacity: note.fontMenuOpen ? 1 : 0
            scale: note.fontMenuOpen ? 1 : 0.96
            transformOrigin: Item.TopRight
            Behavior on opacity { NumberAnimation { duration: 140 } }
            Behavior on scale { NumberAnimation { duration: 160; easing.type: Easing.OutCubic } }

            Rectangle {
                id: slip
                anchors.fill: parent
                radius: 6
                gradient: Gradient {
                    GradientStop { position: 0; color: "#fffbe3" }
                    GradientStop { position: 1; color: "#fbf0bd" }
                }
                border.width: 1
                border.color: Qt.rgba(0.55, 0.42, 0.05, 0.18)
                layer.enabled: true
                layer.effect: MultiEffect {
                    shadowEnabled: true
                    shadowColor: "#000000"
                    shadowOpacity: 0.35
                    shadowBlur: 0.5
                    shadowVerticalOffset: 3
                }
            }

            Column {
                id: fontCol
                x: 6
                y: 6
                width: parent.width - 12

                Repeater {
                    model: note.installedFonts

                    Rectangle {
                        id: opt
                        required property var modelData
                        readonly property bool current: modelData.family === note.hand
                        width: fontCol.width
                        height: 36
                        radius: 4
                        color: optArea.containsMouse ? Qt.rgba(0.55, 0.42, 0.05, 0.12)
                            : current ? Qt.rgba(0.55, 0.42, 0.05, 0.07) : "transparent"
                        Behavior on color { ColorAnimation { duration: 100 } }

                        Text {
                            anchors.left: parent.left
                            anchors.leftMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            text: opt.modelData.family
                            color: note.ink
                            font.family: opt.modelData.family
                            font.pixelSize: opt.modelData.title
                        }
                        Text {
                            anchors.right: parent.right
                            anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            visible: opt.current
                            text: Theme.check
                            color: note.pencil
                            font.family: Theme.font
                            font.pixelSize: 12
                        }
                        MouseArea {
                            id: optArea
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: note.setFont(opt.modelData.family)
                        }
                    }
                }
            }
        }

        // ---- washi tape, torn at both ends ----
        Item {
            id: tape
            x: body.px + body.pw / 2 - width / 2 + 8
            y: body.py - 12
            width: 112
            height: 26
            rotation: -2.5
            antialiasing: true

            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer
                ShapePath {
                    strokeWidth: 0
                    strokeColor: "transparent"
                    fillGradient: LinearGradient {
                        x1: 0; y1: 0; x2: 0; y2: tape.height
                        GradientStop { position: 0; color: Qt.rgba(0.93, 0.95, 1.0, 0.62) }
                        GradientStop { position: 1; color: Qt.rgba(0.85, 0.88, 0.95, 0.5) }
                    }
                    startX: 3; startY: 0
                    PathLine { x: tape.width - 2; y: 0 }
                    // torn right end
                    PathLine { x: tape.width; y: 5 }
                    PathLine { x: tape.width - 3; y: 9 }
                    PathLine { x: tape.width - 1; y: 14 }
                    PathLine { x: tape.width - 4; y: 19 }
                    PathLine { x: tape.width - 1; y: 23 }
                    PathLine { x: tape.width - 3; y: tape.height }
                    PathLine { x: 2; y: tape.height }
                    // torn left end
                    PathLine { x: 0; y: 21 }
                    PathLine { x: 3; y: 17 }
                    PathLine { x: 0; y: 12 }
                    PathLine { x: 4; y: 8 }
                    PathLine { x: 1; y: 4 }
                    PathLine { x: 3; y: 0 }
                }
            }
            // faint printed stripes on the washi
            Row {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 10
                spacing: 9
                clip: true
                opacity: 0.18
                Repeater {
                    model: 10
                    Rectangle { width: 3; height: tape.height; color: "#7a8cc9" }
                }
            }
        }
    }
}
