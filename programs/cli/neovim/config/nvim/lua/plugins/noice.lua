-- ==========================================================================
-- NOICE
-- ==========================================================================
-- Minimalistic command line, messages and notifications UI.
local colors = require("config.foot_theme")

return {
	"folke/noice.nvim",
	event = "VeryLazy",
	dependencies = {
		"MunifTanjim/nui.nvim",
	},

	opts = {
		lsp = {
			override = {
				["vim.lsp.util.convert_input_to_markdown_lines"] = true,
				["vim.lsp.util.stylize_markdown"] = true,
				["cmp.entry.get_documentation"] = true,
			},
		},
		presets = {
			command_palette = true,
			long_message_to_split = true,
			lsp_doc_border = true,
		},
		views = {
			cmdline_popup = {
				position = { row = 5, col = "50%" },
				size = { width = 60, height = "auto" },
				border = { style = "rounded" },
			},
			popupmenu = {
				relative = "editor",
				position = { row = 8, col = "50%" },
				size = { width = 60, height = 10 },
				border = { style = "rounded" },
			},
		},
		routes = {
			{
				filter = { event = "msg_show", kind = "search_count" },
				opts = { skip = true },
			},
		},
	},

	config = function(_, opts)
		require("noice").setup(opts)
		vim.api.nvim_set_hl(0, "NoiceCmdlinePopupBorder", { fg = colors.blue, bg = "NONE" })
		vim.api.nvim_set_hl(0, "NoicePopupmenuBorder", { fg = colors.blue, bg = "NONE" })
	end,
}
