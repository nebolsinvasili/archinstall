-- ==========================================================================
-- TREESITTER (Syntax Highlighting & Indentation)
-- ==========================================================================
-- nvim-treesitter is a full rewrite (2025): parser management via
-- require('nvim-treesitter').install / :TSUpdate, highlighting is the
-- native `vim.treesitter.start()`. Does NOT support lazy-loading.
return {
	"nvim-treesitter/nvim-treesitter",
	lazy = false,
	build = ":TSUpdate",

	config = function()
		local parsers = {
			"bash",
			"c",
			"cpp",
			"css",
			"csv",
			"html",
			"javascript",
			"json",
			"lua",
			"markdown",
			"python",
			"rust",
			"tsv",
			"typescript",
			"vim",
			"yaml",
		}

		-- Install missing parsers (async; no-op when already installed).
		if vim.fn.executable("tree-sitter") == 1 then
			pcall(function()
				require("nvim-treesitter").install(parsers)
			end)
		end

		-- Highlighting: enable `vim.treesitter.start()` for known filetypes.
		vim.api.nvim_create_autocmd("FileType", {
			pattern = parsers,
			callback = function()
				-- Parser may be missing (e.g. csv/tsv not installed yet); fall
				-- back to Vim syntax highlighting in that case.
				if pcall(vim.treesitter.start) then
					return
				end
				vim.bo.syntax = vim.bo.filetype
			end,
		})

		-- Experimental tree-sitter indentation for the same filetypes.
		vim.api.nvim_create_autocmd("FileType", {
			pattern = parsers,
			callback = function()
				vim.bo.indentexpr = "v:lua.require'nvim-treesitter'.indentexpr()"
				vim.wo.foldmethod = "expr"
				vim.wo.foldexpr = "v:lua.vim.treesitter.foldexpr()"
				vim.wo.foldenable = true
				vim.o.foldlevelstart = 99
			end,
		})

		-- Block navigation keymaps (functions/loops) with `[`/`]` prefix.
		local blocks = require("config.blocks")
		local function goto_block_edge(node, is_end)
			if not node then
				return
			end
			local sr, sc, er, ec = node:range()
			local row, col = is_end and er or sr, is_end and ec or sc
			vim.api.nvim_win_set_cursor(0, { row + 1, col })
		end

		local function current_block()
			return blocks.current()
		end

		local function parent_block()
			return blocks.parent_of(current_block())
		end

		local function child_block()
			return blocks.child_of(current_block())
		end

		vim.keymap.set("n", "[f", function()
			goto_block_edge(current_block(), false)
		end, { desc = "Начало блока" })

		vim.keymap.set("n", "]f", function()
			goto_block_edge(current_block(), true)
		end, { desc = "Конец блока" })

		vim.keymap.set("v", "[v", function()
			local node = current_block()
			if not node then
				return
			end
			local sr, sc, er, ec = node:range()
			vim.api.nvim_win_set_cursor(0, { sr + 1, sc })
			vim.cmd("normal! V")
			vim.api.nvim_win_set_cursor(0, { er + 1, ec })
		end, { desc = "Выделить блок" })

		vim.keymap.set("n", "[z", "zc", { desc = "Свернуть блок" })
		vim.keymap.set("n", "]z", "zo", { desc = "Развернуть блок" })

		vim.keymap.set("n", "[p", function()
			local node = parent_block()
			if node then
				local sr, sc = node:range()
				vim.api.nvim_win_set_cursor(0, { sr + 1, sc })
			end
		end, { desc = "Родительский блок" })

		vim.keymap.set("n", "]p", function()
			local node = child_block()
			if node then
				local sr, sc = node:range()
				vim.api.nvim_win_set_cursor(0, { sr + 1, sc })
			end
		end, { desc = "Вложенный блок" })

		vim.keymap.set("n", "[c", function()
			local ok, ctx = pcall(require, "treesitter-context")
			if ok and ctx.toggle then
				ctx.toggle()
			end
		end, { desc = "Переключить контекст блоков" })
	end,
}
