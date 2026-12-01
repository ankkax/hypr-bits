-- hypr-bits: keybinds and the Sketch window rule.
-- https://github.com/ankkax/hypr-bits
--
-- install.sh copies this to ~/.config/hypr/hypr_bits.lua.  Load it from your
-- hyprland.lua:
--   Omarchy:         require("hypr.hypr_bits")
--   plain Hyprland:  require("hypr_bits")
-- Change the keys here as you like.

local hypr_bits = (os.getenv("HOME") or "") .. "/.local/bin/hypr-bits"

-- On Omarchy, o.bind also lists the binds in its keybinding menu.
local function bind(keys, description, command)
	if o and o.bind then
		o.bind(keys, description, command)
	else
		hl.bind(keys, hl.dsp.exec_cmd(command))
	end
end

bind("SUPER + ALT + D", "Sketch", hypr_bits .. " sketch")
bind("SUPER + ALT + N", "Notes", hypr_bits .. " notes")
bind("SUPER + ALT + C", "LanClip: text to / from your other computer", hypr_bits .. " lanclip")

-- Sketch: floating, centred, no border, rounded like a box
hl.window_rule({
	name = "hypr-bits-sketch",
	match = { class = "^org\\.quickshell$", title = "^Sketch$" },
	float = true,
	center = true,
	size = "1100 720",
	border_size = 0,
	rounding = 12,
})
