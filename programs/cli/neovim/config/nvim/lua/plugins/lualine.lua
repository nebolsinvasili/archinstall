-- ==========================================================================
-- STATUSLINE (lualine)
-- ==========================================================================
-- Colors are taken from the foot terminal palette (lua/config/foot_theme.lua).
-- Section separators are full blocks so section edges stay square.
local colors = require("config.foot_theme")

local theme = {
	normal = {
		a = { bg = colors.blue, fg = colors.bg, gui = "bold" },
		b = { bg = colors.black, fg = colors.white },
		c = { bg = "NONE", fg = colors.fg },
	},
	insert = {
		a = { bg = colors.green, fg = colors.bg, gui = "bold" },
		b = { bg = colors.black, fg = colors.white },
		c = { bg = "NONE", fg = colors.fg },
	},
	visual = {
		a = { bg = colors.yellow, fg = colors.bg, gui = "bold" },
		b = { bg = colors.black, fg = colors.white },
		c = { bg = "NONE", fg = colors.fg },
	},
	replace = {
		a = { bg = colors.red, fg = colors.bg, gui = "bold" },
		b = { bg = colors.black, fg = colors.white },
		c = { bg = "NONE", fg = colors.fg },
	},
	command = {
		a = { bg = colors.magenta, fg = colors.bg, gui = "bold" },
		b = { bg = colors.black, fg = colors.white },
		c = { bg = "NONE", fg = colors.fg },
	},
	terminal = {
		a = { bg = colors.cyan, fg = colors.bg, gui = "bold" },
		b = { bg = colors.black, fg = colors.white },
		c = { bg = "NONE", fg = colors.fg },
	},
	inactive = {
		a = { bg = "NONE", fg = colors.bright_black, gui = "bold" },
		b = { bg = "NONE", fg = colors.bright_black },
		c = { bg = "NONE", fg = colors.bright_black },
	},
}

return {
	"nvim-lualine/lualine.nvim",
	dependencies = { "nvim-tree/nvim-web-devicons" },

	config = function()
		require("lualine").setup({
			options = {
				theme = theme,
				component_separators = "|",
				section_separators = { left = "█", right = "█" },
			},
			sections = {
				lualine_a = { { "mode", separator = { left = "█" }, padding = { left = 1, right = 1 } } },
				lualine_b = {
					{ "branch", padding = { left = 1, right = 1 } },
					{ "diff", padding = { left = 1, right = 1 } },
					{ "diagnostics", padding = { left = 1, right = 1 } },
				},
				lualine_c = { { "filename", padding = { left = 1, right = 1 } } },
				lualine_x = { { "filetype", padding = { left = 1, right = 1 } } },
				lualine_y = {},
				lualine_z = { { "location", separator = { right = "█" }, padding = { left = 1, right = 1 } } },
			},
			inactive_sections = {
				lualine_a = { "filename" },
				lualine_b = {},
				lualine_c = {},
				lualine_x = {},
				lualine_y = {},
				lualine_z = { "location" },
			},
			tabline = {},
			winbar = {},
			inactive_winbar = {},
			extensions = {},
		})
	end,
}
