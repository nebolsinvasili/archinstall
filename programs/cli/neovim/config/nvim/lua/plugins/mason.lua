-- ==========================================================================
-- MASON (Tool Installer)
-- ==========================================================================
return {
	"williamboman/mason.nvim",
	cmd = "Mason",
	dependencies = {
		"williamboman/mason-lspconfig.nvim",
		"WhoIsSethDaniel/mason-tool-installer.nvim",
	},

	config = function()
		local mason = require("mason")
		local mason_lspconfig = require("mason-lspconfig")
		local mason_tool_installer = require("mason-tool-installer")

		mason.setup({
			ui = {
				icons = {
					package_installed = "✓",
					package_pending = "➜",
					package_uninstalled = "✗",
				},
			},
		})

		-- Formatters and linters installed automatically.
		mason_tool_installer.setup({
			ensure_installed = {
				"prettier",
				"stylua",
				"black",
				"isort",
				"flake8",
				"shellcheck",
				"shfmt",
				"clang-format",
				"eslint_d",
			},
		})

		-- Language servers installed automatically.
		-- jdtls and clangd are provided by system packages (AUR `jdtls`, `clang`),
		-- so they are enabled explicitly in lua/plugins/lspconfig.lua.
		mason_lspconfig.setup({
			ensure_installed = {
				"lua_ls",
				"pyright",
				"gopls",
				"rust_analyzer",
			},
			-- automatic_enable (default true) starts installed servers via
			-- `vim.lsp.enable` (nvim-lspconfig 1.0 / Nvim 0.11+).
		})
	end,
}
