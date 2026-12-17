-- ==========================================================================
-- COLORIZER
-- ==========================================================================
-- Highlights color codes (hex, RGB, names, rgb()/hsl()) inline.
return {
	"NvChad/nvim-colorizer.lua",
	event = "BufReadPost",

	config = function()
		require("colorizer").setup({
			filetypes = {
				"*",
				"!TelescopePrompt",
				"!TelescopeResults",
				"!help",
				"!DiffviewFiles",
			},
			user_default_options = {
				RGB = true,
				RRGGBB = true,
				names = true,
				RRGGBBAA = true,
				AARRGGBB = false,
				rgb_fn = true,
				hsl_fn = true,
				css = false,
				css_fn = false,
				mode = "background",
				tailwind = false,
				virtualtext = "■",
			},
			buftypes = {
				"*",
				"!prompt",
				"!popup",
			},
		})
	end,
}
