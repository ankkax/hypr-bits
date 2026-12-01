#!/bin/sh
# Install hypr-bits for the current user.
#
#   ./install.sh                 install everything (sketch, notes, lanclip)
#   ./install.sh sketch          only some
#   ./install.sh --uninstall     remove the programs, the launcher and the
#                                keybind file (your notes stay)
#
# Puts the programs in ~/.local/share/hypr-bits/, the launcher in
# ~/.local/bin/hypr-bits, and keybinds + window rule in
# ~/.config/hypr/hypr_bits.lua (only if that file doesn't exist yet, so your
# changes to it are kept).  Nothing else in your config is touched.  Run it
# again after a git pull to update.

set -eu

src=$(dirname "$(readlink -f "$0")")
data=${XDG_DATA_HOME:-$HOME/.local/share}/hypr-bits
bin=$HOME/.local/bin
hypr=${XDG_CONFIG_HOME:-$HOME/.config}/hypr
all="sketch notes lanclip"

say() { printf '%s\n' "$*"; }

if [ "${1:-}" = --uninstall ]; then
	for p in $all; do
		[ -x "$bin/hypr-bits" ] && "$bin/hypr-bits" quit "$p" 2>/dev/null || true
	done
	rm -rf "$data"
	rm -f "$bin/hypr-bits" "$bin/lanclip"
	if [ -f "$hypr/hypr_bits.lua" ]; then
		rm -f "$hypr/hypr_bits.lua"
		say "Removed $hypr/hypr_bits.lua: take the require(...) line out of your hyprland.lua."
	fi
	say "hypr-bits removed.  Your notes are still in ${XDG_STATE_HOME:-$HOME/.local/state}/hypr-bits."
	exit 0
fi

pieces=${*:-$all}
for p in $pieces; do
	case " $all " in *" $p "*) ;; *) say "unknown: $p (choose from: $all)"; exit 1 ;; esac
done

# what's needed
missing=""
command -v qs >/dev/null 2>&1 || missing="$missing quickshell"
command -v wl-copy >/dev/null 2>&1 || missing="$missing wl-clipboard"
if [ -n "$missing" ]; then
	say "Missing:$missing"
	say "Install with:  sudo pacman -S$missing"
	exit 1
fi

mkdir -p "$data" "$bin"
for p in $pieces; do
	[ -x "$bin/hypr-bits" ] && "$bin/hypr-bits" quit "$p" 2>/dev/null || true   # restart with the new files
	rm -rf "${data:?}/$p"
	cp -rL "$src/$p" "$data/$p"
	say "installed $p -> $data/$p"
done
install -m755 "$src/bin/hypr-bits" "$bin/hypr-bits"
say "installed launcher -> $bin/hypr-bits"
case " $pieces " in *" lanclip "*)
	install -m755 "$src/bin/lanclip" "$bin/lanclip"
	say "installed lanclip  -> $bin/lanclip"
	"$bin/lanclip" host >/dev/null 2>&1 || lanclip_hint=1
	;;
esac

mkdir -p "$hypr"
if [ -f "$hypr/hypr_bits.lua" ]; then
	say "kept your $hypr/hypr_bits.lua (compare with hyprland/hypr-bits.lua for new things)"
else
	cp "$src/hyprland/hypr-bits.lua" "$hypr/hypr_bits.lua"
	say "installed keybinds -> $hypr/hypr_bits.lua"
fi

# is it loaded from hyprland.lua?
if [ -f "$hypr/hyprland.lua" ] && grep -q 'hypr_bits' "$hypr/hyprland.lua"; then
	say ""
	say "Done.  Super+Alt+D: Sketch, Super+Alt+N: Notes, Super+Alt+C: LanClip."
else
	say ""
	say "Last step: load the keybinds by adding this line to $hypr/hyprland.lua"
	if [ -f "$hypr/hyprland.lua" ] && grep -q 'default.hypr.omarchy' "$hypr/hyprland.lua"; then
		say "(Omarchy: near the end, after your own require lines):"
		say ""
		say '    require("hypr.hypr_bits")'
	else
		say ""
		say '    require("hypr_bits")'
	fi
	say ""
	say "Hyprland reloads by itself.  Then: Super+Alt+D Sketch, Super+Alt+N Notes, Super+Alt+C LanClip."
fi
if [ -n "${lanclip_hint:-}" ]; then
	say ""
	say "LanClip: tell it your other computer (needs SSH key login there):"
	say "    lanclip host user@address"
fi
