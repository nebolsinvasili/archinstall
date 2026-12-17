-- ==========================================================================
-- COMPLETION ENGINE (blink.cmp)
-- ==========================================================================
-- Fast completion engine with LSP, buffer, path, snippets and cmdline
-- sources. Snippets are provided by LuaSnip (see lua/plugins/luasnip.lua).
return {
	"saghen/blink.cmp",
	version = "1.*",
	event = { "InsertEnter", "CmdlineEnter" },
	dependencies = {
		"L3MON4D3/LuaSnip",
	},

	opts = {
		-- Use LuaSnip for expanding and navigating snippets.
		snippets = { preset = "luasnip" },

		-- Completion sources in priority order.
		sources = {
			default = { "lsp", "path", "snippets", "buffer" },
		},

		-- Icons for completion kinds (Nerd Font, same set as the old config).
		appearance = {
			nerd_font_variant = "mono",
			kind_icons = {
				Array = "",
				Boolean = "",
				Class = "",
				Color = "",
				Constant = "",
				Constructor = "",
				Enum = "",
				EnumMember = "",
				Event = "",
				Field = "",
				File = "",
				Folder = "󰉋",
				Function = "",
				Interface = "",
				Key = "",
				Keyword = "",
				Method = "",
				Module = "",
				Namespace = "",
				Null = "󰟢",
				Number = "",
				Object = "",
				Operator = "",
				Package = "",
				Property = "",
				Reference = "",
				Snippet = "",
				String = "",
				Struct = "פּ",
				Text = "",
				TypeParameter = "",
				Unit = "",
				Value = "",
				Variable = "",
			},
		},

		completion = {
			-- Show the documentation popup when an item is selected.
			documentation = {
				auto_show = true,
				window = { border = "rounded" },
			},
			-- Ghost text preview in the buffer.
			ghost_text = { enabled = true },
			list = {
				selection = {
					-- Keep the first item unselected until the user picks one.
					preselect = false,
					auto_insert = false,
				},
			},
			-- Menu window border, matching the rounded UI style.
			menu = {
				border = "rounded",
				winhighlight = "Normal:BlinkCmpMenu,FloatBorder:BlinkCmpMenuBorder,CursorLine:BlinkCmpMenuSelection,Search:None",
			},
		},

		-- Keymaps: navigate the menu, accept with <CR>, Tab jumps snippet
		-- placeholders and never blindly inserts the first item.
		keymap = {
			preset = "default",
			["<CR>"] = { "accept", "fallback" },
			["<Tab>"] = { "snippet_forward", "fallback" },
			["<S-Tab>"] = { "snippet_backward", "fallback" },
			-- Manual documentation toggle (signature help is disabled by default).
			["<C-k>"] = { "show_documentation", "hide_documentation", "fallback" },
		},
	},

	config = function(_, opts)
		local colors = require("config.foot_theme")
		require("blink.cmp").setup(opts)

		-- Keep menu/documentation backgrounds transparent (matching the rest
		-- of the UI) and tint borders with the foot blue palette.
		vim.api.nvim_set_hl(0, "BlinkCmpMenuBorder", { fg = colors.blue, bg = "NONE" })
		vim.api.nvim_set_hl(0, "BlinkCmpDocBorder", { fg = colors.blue, bg = "NONE" })
		vim.api.nvim_set_hl(0, "BlinkCmpMenu", { fg = colors.fg, bg = "NONE" })
		vim.api.nvim_set_hl(0, "BlinkCmpDoc", { fg = colors.fg, bg = "NONE" })
	end,
}
