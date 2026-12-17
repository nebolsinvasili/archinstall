-- ==========================================================================
-- WHICH-KEY
-- ==========================================================================
-- Minimalistic keymap hints.
return {
	"folke/which-key.nvim",
	event = "VeryLazy",

	opts = {
		preset = "helix",
		win = {
			border = "rounded",
			padding = { 1, 2 },
			wo = {
				winblend = 0,
			},
		},
		layout = {
			width = { min = 20 },
			spacing = 1,
		},
		icons = {
			breadcrumb = "»",
			separator = "➜",
			group = "+",
		},
		spec = {
			{ "<leader>e", desc = "Проводник" },
		},
	},

	keys = {
		{
			"<leader>?",
			function()
				require("which-key").show({ global = false })
			end,
			desc = "Буферные клавиши",
		},
	},
}
