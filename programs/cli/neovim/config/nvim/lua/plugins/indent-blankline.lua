-- ==========================================================================
-- INDENT-BLANKLINE
-- ==========================================================================
-- Indent guides and scope lines so nested loops/functions stay visible.
local colors = require("config.foot_theme")
local blocks = require("config.blocks")

return {
	"lukas-reineke/indent-blankline.nvim",
	main = "ibl",
	event = { "BufReadPost", "BufNewFile" },

	opts = {
		indent = {
			char = "│",
			tab_char = "│",
			smart_indent_cap = true,
		},
		scope = {
			enabled = true,
			show_start = false,
			show_end = false,
			include = {
				node_type = blocks.types,
			},
		},
		exclude = {
			filetypes = { "NvimTree", "help", "lazy", "mason", "noice", "which-key" },
		},
	},

	config = function(_, opts)
		require("ibl").setup(opts)
		vim.api.nvim_set_hl(0, "IblIndent", { fg = colors.black, bg = "NONE" })
		vim.api.nvim_set_hl(0, "IblScope", { fg = colors.blue, bg = "NONE" })
	end,
}
