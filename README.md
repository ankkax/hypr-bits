# hypr-bits

Small, standalone extras for **Hyprland** and **Omarchy**, built with
Quickshell.  Each one is its own little program: no bar or shell to replace,
nothing in your config changed except one keybind file.  On Omarchy they take
their colours from your current theme.

| | |
| --- | --- |
| **Sketch** — a drawing box for quick mock-ups.  Draw what you mean, copy it, paste it into a chat (Claude, a colleague) or save a PNG. | ![Sketch](docs/sketch.png) |
| **Notes** — a sticky note in the corner of your screen.  Type, close, it's still there next time.  A fresh page every day, a calendar to go to any day, the scroll wheel flips pages; save a page as a Markdown file. | ![Notes](docs/notes.png) |
| **LanClip** — text between your computers' clipboards (desktop ⇄ laptop) over SSH.  Copy here, Super+Alt+C, Enter: it's on the other one. | ![LanClip](docs/lanclip.png) |

## Install

Works on any Hyprland with a Lua config (current Hyprland, Omarchy 4).

```sh
git clone https://github.com/ankkax/hypr-bits.git ~/src/hypr-bits
cd ~/src/hypr-bits
./install.sh
```

It tells you the last step: one line to add to `~/.config/hypr/hyprland.lua`.

- **Omarchy**, near the end after your own `require` lines:

  ```lua
  require("hypr.hypr_bits")
  ```

- **Plain Hyprland**:

  ```lua
  require("hypr_bits")
  ```

Hyprland reloads by itself.  Then:

| Keys | |
| --- | --- |
| **Super+Alt+D** | Sketch (draw) |
| **Super+Alt+N** | Notes |
| **Super+Alt+C** | LanClip |
| **Super+Q** | with a note or LanClip open: puts it away (instead of closing the window behind it); otherwise closes the window as usual |

The keys and the Sketch window rule are in `~/.config/hypr/hypr_bits.lua`;
change them there.  On Omarchy they also show up in the keybinding menu.

**Needs:** `quickshell`, `wl-clipboard` and (for LanClip) `openssh` (Omarchy has both; elsewhere
`sudo pacman -S quickshell wl-clipboard`), and a Nerd Font for the icons
(`JetBrainsMono Nerd Font`, Omarchy's default).

**Update:** `git pull && ./install.sh`.  Your keybind file and notes are kept.

**Remove:** `./install.sh --uninstall`, then take the `require` line out of
`hyprland.lua`.  Your notes stay in `~/.local/state/hypr-bits/`.

## Setting up a new computer

The whole thing, e.g. a fresh Omarchy laptop:

```sh
git clone https://github.com/ankkax/hypr-bits.git ~/src/hypr-bits
~/src/hypr-bits/install.sh
echo 'require("hypr.hypr_bits")' >> ~/.config/hypr/hyprland.lua    # Omarchy
```

Want the notes from your other computer too?  Copy
`~/.local/state/hypr-bits/notes.json` over.

## Sketch

A plain rounded box; the toolbar fades in when the pointer is near the
bottom edge.

- **Tools:** pen, line, box (rounded rectangle; "fill" makes it solid), eraser
- **Colours:** your theme's colours plus black and white; four pen sizes
- **Light / dark paper**, undo, clear, copy, save, hide
- **Keys:** Ctrl+Z undo, Ctrl+C copy the picture to the clipboard, Ctrl+S
  save a PNG to `~/Pictures/Sketches/`, Escape hide
- It's a normal window: Super+drag moves it, your close-window key closes it.  Dragging the
  toolbar's empty space moves it too, the bottom-right corner resizes it.
- Closing it keeps the drawing until you clear it (or log out).

## Notes

A yellow sticky note with washi tape, hanging in the top-right corner under
your bar.

- Saved as you type (`~/.local/state/hypr-bits/notes.json`)
- **A page a day:** opening it shows today's page, a fresh one the first time
  each day (empty days aren't kept).  Click the date at the top for a
  calendar: go back to any day (days you wrote on have a dot), or ahead to
  leave yourself a note for that day.  Pages from before this are kept,
  undated, in front.
- **Pages:** the scroll wheel flips them (over a long page it scrolls the text
  first); the buttons that show on hover flip pages, add one for the same day,
  delete one (click twice), save the page as
  `~/Documents/Notes/<date> <first line>.md`
- **Aa:** pick the handwriting font.  It uses the first one installed of
  Caveat, Patrick Hand, Kalam, Gochi Hand, Shadows Into Light (all free on
  Google Fonts), else a serif.
- Middle-click pastes the last text you selected anywhere
- Escape or a click outside puts it away

It opens on the screen you're on.  From a bar button,
`hypr-bits notes at <x>` (x = the middle of the button on screen) hangs it
under the button.

To hang it somewhere else, change `corner` (`"right"`, `"left"`,
`"center"`) at the top of `~/.local/share/hypr-bits/notes/shell.qml`, then
`hypr-bits quit notes`.

## LanClip

Copy text on one computer, paste it on the other.  Works over SSH on your
home network, in both directions, with nothing running in between.

- **Super+Alt+C** opens a box with your clipboard's text, selected.
  **Enter** puts it on the other computer's clipboard (it shows a
  notification there); type first to send something else.
- **Ctrl+G** gets the other computer's clipboard, into the box and onto
  this clipboard, ready to paste.
- **Shift+Enter** new line, **Esc** close.  Text only, no images or files.

### Setting it up

1. **SSH key login to the other computer**, no password.  On the other
   computer turn on the SSH server (Omarchy: `omarchy-setup-security-sshd`,
   it also opens the firewall), then from this one:

   ```sh
   ssh-copy-id you@192.168.1.20     # the other computer's user and address
   ```

2. **Tell LanClip where it is** (once):

   ```sh
   lanclip host you@192.168.1.20    # or a Host name from ~/.ssh/config
   ```

3. **Both ways:** do the same on the other computer, pointing back at this
   one (install hypr-bits there too, `ssh-copy-id`, `lanclip host`).

Test from a terminal: `echo hello | lanclip send -`, then
`lanclip get -` on the other one.  If the address changes now and then,
give the computer a fixed one in your router (DHCP reservation).

### A Mac (or a machine without Hyprland)

The box is Hyprland only, but the work is done by `bin/lanclip`, a plain
shell script that also runs on **macOS** (it uses `pbcopy` / `pbpaste`
there).  Copy it to `~/.local/bin/lanclip` on the Mac, `lanclip host` your
Linux machine, and bind `lanclip send` / `lanclip get` to keys (Shortcuts app,
Raycast, skhd...).  To reach the Mac from Linux, turn on **System Settings →
General → Sharing → Remote Login**.  *(Not tested on a Mac yet.)*

## Bar buttons (optional)

The keybinds are all you need.  For a button in the bar as well, the
command to run is `hypr-bits sketch` or `hypr-bits notes`.

**Omarchy** (not tested yet): add a custom module to
`bar.layout.right` in `~/.config/omarchy/shell.json`:

```json
{ "id": "sketch", "type": "command", "exec": "echo 󰏫", "interval": 3600,
  "tooltip": "Sketch", "onClick": "~/.local/bin/hypr-bits sketch" }
```

**Waybar**:

```json
"custom/sketch": { "format": "󰏫", "tooltip-format": "Sketch",
                   "on-click": "~/.local/bin/hypr-bits sketch" }
```

## How it works

Each piece is a small Quickshell config in `~/.local/share/hypr-bits/<name>`.
The `hypr-bits` command starts it the first time (it then stays running in
the background, so it opens instantly) and sends it `toggle` / `open` /
`close` over Quickshell's IPC.  `hypr-bits quit <name>` stops it.

```
sketch/ notes/ lanclip/ the programs (shell.qml + the window)
common/Theme.qml       colours (Omarchy theme or Tokyo Night), font, icons
bin/hypr-bits          the launcher
bin/lanclip            LanClip's send / get over ssh (also usable alone)
hyprland/hypr-bits.lua keybinds and window rule
install.sh
```

Logs, if something doesn't show up: `qs log -p ~/.local/share/hypr-bits/sketch`.

## License

MIT
