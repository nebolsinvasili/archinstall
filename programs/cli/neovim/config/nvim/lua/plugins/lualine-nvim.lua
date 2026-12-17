-- Import user environment settings
local env = require("config.user_env").config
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
		local conditions = {
			buffer_not_empty = function()
				return vim.fn.empty(vim.fn.expand("%:t")) ~= 1
			end,
			hide_in_width = function()
				return vim.fn.winwidth(0) > 80
			end,
			check_git_workspace = function()
				local filepath = vim.fn.expand("%:p:h")
				local gitdir = vim.fn.finddir(".git", filepath .. ";")
				return gitdir and #gitdir > 0 and #gitdir < #filepath
			end,
		}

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
		local diff = {
			"diff",
			colored = true,
			symbols = { added = " ", modified = " ", removed = " " },
			padding = { left = 2, right = 10 },
		}
		local lsp = {
			-- LSP server name .
			function()
				local msg = "No Active Lsp"
				local buf_ft = vim.api.nvim_buf_get_option(0, "filetype")
				local clients = vim.lsp.get_active_clients()
				if next(clients) == nil then
					return msg
				end
				for _, client in ipairs(clients) do
					local filetypes = client.config.filetypes
					if filetypes and vim.fn.index(filetypes, buf_ft) ~= -1 then
						return client.name
					end
				end
				return msg
			end,
			icon = " LSP:",
			symbols = {
				-- Standard unicode symbols to cycle through for LSP progress:
				spinner = { "⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏" },
				-- Standard unicode symbol for when LSP is done:
				done = "✓",
				-- Delimiter inserted between LSP names:
				separator = " ",
			},
			color = { fg = "#ffffff", gui = "bold" },
			padding = { left = 1, right = 1 },
			ignore_lsp = {}, -- List of LSP names to ignore (e.g., `null-ls`):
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

		local encoding = {
			"encoding",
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
				lualine_a = {
					mode,
				},
				lualine_b = {
					branch,
				},
				lualine_c = {
					filename,
				},
				lualine_x = {
					diagnostics,
					diff,
					lsp,
					filetype,
				},
				lualine_y = {
					-- encoding,
					fileformat,
				},
				lualine_z = {
					location,
				},
			},
			inactive_sections = {
				lualine_a = {
					mode,
				},
				lualine_b = {
					branch,
				},
				lualine_c = {
					filename,
				},
				lualine_x = {
					diagnostics,
					diff,
					lsp,
					filetype,
				},
				lualine_y = {
					-- encoding,
					fileformat,
				},
				lualine_z = {
					location,
				},
			},
			tabline = { -- If you want tabline to shift too
				-- lualine_a = { nvim_tree_shift },
			},
			extensions = {
				"fugitive",
				"nvim-tree",
				"lazy",
				"mason",
				"man",
			},
		}

		require("lualine").setup(config)
	end,
}
