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

-- Super+Q (your close-window key) puts an open note or LanClip box away
-- instead of closing the window behind it; with neither open it closes the
-- window as before.  Remove this block to keep Super+Q as it was.
local boxes = { ["hypr-bits-notes"] = "notes", ["hypr-bits-lanclip"] = "lanclip" }
hl.unbind("SUPER + Q")
hl.bind("SUPER + Q", function()
	for _, layer in ipairs(hl.get_layers()) do
		local box = boxes[layer.namespace]
		if box and layer.mapped ~= false then
			hl.exec_cmd(hypr_bits .. " " .. box .. " close")
			return
		end
	end
	hl.dispatch(hl.dsp.window.close())
end, o and { description = "Close window (or an open note / LanClip box)" } or nil)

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
