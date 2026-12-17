-- ==========================================================================
-- INDENT-BLANKLINE
-- ==========================================================================
-- Indent guides and scope lines so nested loops/functions stay visible.
local colors = require("config.foot_theme")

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
				node_type = {
					lua = { "function_declaration", "function_definition", "do_statement", "if_statement", "for_statement", "while_statement", "repeat_statement" },
					python = { "function_definition", "class_definition", "if_statement", "for_statement", "while_statement", "try_statement", "with_statement" },
					javascript = { "function_declaration", "function_expression", "arrow_function", "if_statement", "for_statement", "while_statement", "try_statement" },
					typescript = { "function_declaration", "function_expression", "arrow_function", "if_statement", "for_statement", "while_statement", "try_statement" },
					bash = { "function_definition", "if_statement", "for_statement", "while_statement", "case_statement" },
					rust = { "function_item", "if_expression", "for_expression", "while_expression", "loop_expression", "match_expression" },
					c = { "function_definition", "if_statement", "for_statement", "while_statement" },
					cpp = { "function_definition", "if_statement", "for_statement", "while_statement" },
				},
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
