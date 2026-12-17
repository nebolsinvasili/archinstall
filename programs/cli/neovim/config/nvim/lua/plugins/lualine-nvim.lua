-- ==========================================================================
-- STATUSLINE (lualine)
-- ==========================================================================
-- Colors are taken from the foot terminal palette (lua/config/foot_theme.lua).
-- Backgrounds are NONE to keep the statusline transparent.
local colors = require("config.foot_theme")

local theme = {
	normal = {
		a = { bg = colors.blue, fg = colors.bg, gui = "bold" },
		b = { bg = "NONE", fg = colors.fg },
		c = { bg = "NONE", fg = colors.fg },
	},
	insert = {
		a = { bg = colors.green, fg = colors.bg, gui = "bold" },
		b = { bg = "NONE", fg = colors.fg },
		c = { bg = "NONE", fg = colors.fg },
	},
	visual = {
		a = { bg = colors.magenta, fg = colors.bg, gui = "bold" },
		b = { bg = "NONE", fg = colors.fg },
		c = { bg = "NONE", fg = colors.fg },
	},
	replace = {
		a = { bg = colors.red, fg = colors.bg, gui = "bold" },
		b = { bg = "NONE", fg = colors.fg },
		c = { bg = "NONE", fg = colors.fg },
	},
	command = {
		a = { bg = colors.yellow, fg = colors.bg, gui = "bold" },
		b = { bg = "NONE", fg = colors.fg },
		c = { bg = "NONE", fg = colors.fg },
	},
	terminal = {
		a = { bg = colors.cyan, fg = colors.bg, gui = "bold" },
		b = { bg = "NONE", fg = colors.fg },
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
	dependencies = {
		"nvim-tree/nvim-web-devicons",
	},
	config = function()
		local mode = {
			"mode",
			fmt = function(str)
				return str
			end,
			padding = { left = 1, right = 1 },
		}

		local branch = {
			"b:gitsigns_head",
			icon = " ",
		}

		local filename = {
			"filename",
			file_status = true,
			path = 4,
			symbols = { modified = "", readonly = "" },
		}

		local diagnostics = {
			"diagnostics",
			sources = { "nvim_diagnostic" },
			sections = { "error", "warn", "info", "hint" },
			symbols = { error = " ", warn = " ", info = " ", hint = " " },
			colored = true,
			update_in_insert = true,
			always_visible = false,
			padding = { left = 1, right = 3 },
		}

		local filetype = {
			"filetype",
			padding = { left = 1, right = 1 },
		}

		local fileformat = {
			"fileformat",
			symbols = {
				unix = "",
				dos = "",
				mac = "",
			},
		}

		local location = {
			"location",
		}

		local config = {
			options = {
				theme = theme,
				icons_enabled = true,
				section_separators = { left = "", right = "" },
				component_separators = { left = "", right = "" },
				disabled_filetypes = { "alpha" },
				globalstatus = true, -- Matches 'laststatus=3' in config/options.lua
			},
			sections = {
				lualine_a = { mode },
				lualine_b = { branch },
				lualine_c = { filename },
				lualine_x = { diagnostics, filetype },
				lualine_y = { fileformat },
				lualine_z = { location },
			},
			inactive_sections = {
				lualine_a = { mode },
				lualine_b = { branch },
				lualine_c = { filename },
				lualine_x = { diagnostics, filetype },
				lualine_y = { fileformat },
				lualine_z = { location },
			},
			extensions = {
				"lazy",
			},
		}

		require("lualine").setup(config)
	end,
}
