-- ==========================================================================
-- TREESITTER-CONTEXT
-- ==========================================================================
-- Pins the current function/loop header to the top of the window while
-- scrolling inside it.
local colors = require("config.foot_theme")

return {
	"nvim-treesitter/nvim-treesitter-context",
	event = { "BufReadPost", "BufNewFile" },
	dependencies = { "nvim-treesitter/nvim-treesitter" },

	opts = {
		enable = true,
		max_lines = 3,
		multiline_threshold = 1,
		trim_scope = "outer",
		mode = "cursor",
	},

	config = function(_, opts)
		require("treesitter-context").setup(opts)
		vim.api.nvim_set_hl(0, "TreesitterContext", { bg = "NONE" })
		vim.api.nvim_set_hl(0, "TreesitterContextLineNumber", { fg = colors.bright_black, bg = "NONE" })
	end,
}
