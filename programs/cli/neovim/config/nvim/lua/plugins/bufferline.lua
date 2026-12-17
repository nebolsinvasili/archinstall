-- ==========================================================================
-- BUFFERLINE
-- ==========================================================================
-- Panel of open buffers. Colors are taken from the foot terminal palette
-- (lua/config/foot_theme.lua); backgrounds are NONE to stay transparent.
local colors = require("config.foot_theme")

return {
	"akinsho/bufferline.nvim",
	version = "*",
	dependencies = "nvim-tree/nvim-web-devicons",

	config = function()
		vim.opt.termguicolors = true

		require("bufferline").setup({
			options = {
				mode = "buffers",
				themable = true,
				numbers = "none",
				close_command = "bdelete! %d",
				right_mouse_command = "vertical sbuffer %d",
				middle_mouse_command = "bdelete! %d",
				buffer_close_icon = "",
				close_icon = "",
				path_components = 1,
				modified_icon = "●",
				left_trunc_marker = "",
				right_trunc_marker = "",
				max_name_length = 30,
				max_prefix_length = 30,
				tab_size = 20,
				diagnostics = "nvim_lsp",
				diagnostics_indicator = function(count, level)
					local icon = level:match("error") and " " or " "
					return " " .. icon .. count
				end,
				diagnostics_update_in_insert = false,
				color_icons = true,
				show_buffer_icons = true,
				show_buffer_close_icons = true,
				show_close_icon = true,
				persist_buffer_sort = true,
				separator_style = { "█", "█" },
				enforce_regular_tabs = true,
				always_show_bufferline = true,
				show_tab_indicators = false,
				indicator = {
					icon = "▎",
					style = "icon",
				},
				icon_pinned = "󰐃",
				minimum_padding = 1,
				maximum_padding = 5,
				maximum_length = 15,
				sort_by = "insert_at_end",
				hover = {
					enabled = true,
					delay = 100,
					reveal = { "close" },
				},
			},
			highlights = {
				fill = { fg = colors.bright_black, bg = "NONE" },
				background = { fg = colors.white, bg = "NONE" },
				buffer = { fg = colors.white, bg = "NONE" },
				buffer_visible = { fg = colors.white, bg = "NONE" },
				buffer_selected = { fg = colors.cyan, bg = "NONE", bold = true, italic = false },
				close_button = { fg = colors.bright_black, bg = "NONE" },
				close_button_visible = { fg = colors.white, bg = "NONE" },
				close_button_selected = { fg = colors.red, bg = "NONE" },
				separator = { fg = colors.bright_black, bg = "NONE" },
				separator_visible = { fg = colors.bright_black, bg = "NONE" },
				separator_selected = { fg = colors.cyan, bg = "NONE" },
				indicator_selected = { fg = colors.cyan, bg = "NONE" },
				modified = { fg = colors.yellow, bg = "NONE" },
				modified_visible = { fg = colors.yellow, bg = "NONE" },
				modified_selected = { fg = colors.yellow, bg = "NONE" },
				duplicate = { fg = colors.yellow, bg = "NONE" },
				duplicate_visible = { fg = colors.yellow, bg = "NONE" },
				duplicate_selected = { fg = colors.yellow, bg = "NONE" },
				error = { fg = colors.red, bg = "NONE" },
				error_visible = { fg = colors.red, bg = "NONE" },
				error_selected = { fg = colors.red, bg = "NONE" },
				warning = { fg = colors.yellow, bg = "NONE" },
				warning_visible = { fg = colors.yellow, bg = "NONE" },
				warning_selected = { fg = colors.yellow, bg = "NONE" },
				info = { fg = colors.blue, bg = "NONE" },
				info_visible = { fg = colors.blue, bg = "NONE" },
				info_selected = { fg = colors.blue, bg = "NONE" },
				hint = { fg = colors.cyan, bg = "NONE" },
				hint_visible = { fg = colors.cyan, bg = "NONE" },
				hint_selected = { fg = colors.cyan, bg = "NONE" },
			},
		})
	end,
}
