-- ==========================================================================
-- LSP CONFIGURATION (nvim-lspconfig)
-- ==========================================================================
-- Bridges servers installed by Mason with Neovim's built-in LSP client.
-- nvim-lspconfig 1.0 / Nvim 0.11+: servers are started via `vim.lsp.enable`
-- by mason-lspconfig's automatic_enable (see lua/plugins/mason.lua).
return {
	"neovim/nvim-lspconfig",
	event = { "BufReadPre", "BufNewFile" },
	dependencies = {
		"williamboman/mason.nvim",
		"williamboman/mason-lspconfig.nvim",
	},

	config = function()
		vim.api.nvim_create_autocmd("LspAttach", {
			callback = function(event)
				local map = vim.keymap.set
				local opts = { buffer = event.buf, silent = true }

				-- Navigation
				map("n", "gD", vim.lsp.buf.declaration, vim.tbl_extend("force", opts, { desc = "Объявление" }))
				map("n", "K", vim.lsp.buf.hover, vim.tbl_extend("force", opts, { desc = "Документация" }))

				-- Actions
				map("n", "<leader>rn", vim.lsp.buf.rename, vim.tbl_extend("force", opts, { desc = "Переименовать" }))
				map("n", "<leader>ca", vim.lsp.buf.code_action, vim.tbl_extend("force", opts, { desc = "Действия кода" }))
				map("n", "<leader>lf", vim.lsp.buf.format, vim.tbl_extend("force", opts, { desc = "Форматировать буфер" }))

				-- Diagnostics
				map("n", "[d", vim.diagnostic.goto_prev, vim.tbl_extend("force", opts, { desc = "Предыдущая диагностика" }))
				map("n", "]d", vim.diagnostic.goto_next, vim.tbl_extend("force", opts, { desc = "Следующая диагностика" }))
				map("n", "<leader>sq", vim.diagnostic.setloclist, vim.tbl_extend("force", opts, { desc = "Список диагностик" }))
			end,
		})

		vim.diagnostic.config({
			virtual_text = true,
			underline = true,
			signs = true,
			update_in_insert = false,
		})
	end,
}
