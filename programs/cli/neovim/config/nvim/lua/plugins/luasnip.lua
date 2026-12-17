-- ==========================================================================
-- SNIPPET ENGINE (LuaSnip)
-- ==========================================================================
-- Loads friendly-snippets and handles snippet expansion/navigation.
-- blink.cmp uses the `luasnip` preset (see lua/plugins/blink.lua).
return {
	"L3MON4D3/LuaSnip",
	version = "v2.*",
	build = "make install_jsregexp",
	dependencies = { "rafamadriz/friendly-snippets" },
	event = "InsertEnter",

	config = function()
		local ls = require("luasnip")
		local types = require("luasnip.util.types")

		-- Load standard community snippets (friendly-snippets).
		require("luasnip.loaders.from_vscode").lazy_load()

		ls.config.setup({
			history = true, -- Keep around last snippet local to jump back
			update_events = "TextChanged,TextChangedI", -- Update dynamic snippets as you type
			enable_autosnippets = true, -- Enable auto-trigger snippets
			store_selection_keys = "<A-p>", -- Key to store selection for visual snippets

			-- Visual feedback for Choice Nodes (multiple options in a snippet)
			ext_opts = {
				[types.choiceNode] = {
					active = {
						virt_text = { { "●", "GruvboxOrange" } },
					},
				},
			},
		})

		-- Snippet navigation keymaps (Tab/Shift-Tab are handled by blink.cmp;
		-- Alt-based keys remain for quick jumping and choice cycling).
		local smap = { noremap = true, silent = true }

		vim.keymap.set({ "i", "s" }, "<A-k>", function()
			if ls.jumpable(1) then
				ls.jump(1)
			end
		end, smap)

		vim.keymap.set({ "i", "s" }, "<A-j>", function()
			if ls.jumpable(-1) then
				ls.jump(-1)
			end
		end, smap)

		vim.keymap.set({ "i", "s" }, "<A-l>", function()
			if ls.choice_active() then
				ls.change_choice(1)
			end
		end, smap)

		vim.keymap.set({ "i", "s" }, "<A-h>", function()
			if ls.choice_active() then
				ls.change_choice(-1)
			end
		end, smap)
	end,
}
