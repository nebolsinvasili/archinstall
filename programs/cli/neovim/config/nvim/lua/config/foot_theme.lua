-- ==========================================================================
-- FOOT COLOR PALETTE
-- ==========================================================================
-- lua/config/foot_theme.lua
-- Colors copied statically from the foot terminal theme
-- (programs/terminal/foot/config/foot/foot.ini, section [colors-dark]).
-- Keep in sync manually if the foot palette changes.

local palette = {
	-- Base colors
	bg = "#141414",
	fg = "#f9f9f9",

	-- Regular palette (regular0-7)
	black = "#23252e",
	red = "#ff8080",
	green = "#2be491",
	yellow = "#ff9955",
	blue = "#6699cc",
	magenta = "#ff80b2",
	cyan = "#00ccff",
	white = "#cccccc",

	-- Bright palette (bright0-7)
	bright_black = "#666666",
	bright_red = "#ff8080",
	bright_green = "#2be491",
	bright_yellow = "#ff9955",
	bright_blue = "#6699cc",
	bright_magenta = "#ff80b2",
	bright_cyan = "#00ccff",
	bright_white = "#cccccc",
}

return palette
