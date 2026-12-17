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
		"saghen/blink.cmp",
	},

	config = function()
		-- Give LSP servers the extra capabilities blink.cmp supports
		-- (snippet expansion, richer completion item fields).
		vim.lsp.config("*", {
			capabilities = require("blink.cmp").get_lsp_capabilities(),
		})

		-- Server-specific settings (started by mason-lspconfig via vim.lsp.enable).
		vim.lsp.config("lua_ls", {
			settings = {
				Lua = {
					diagnostics = { globals = { "vim" } },
					workspace = { checkThirdParty = false },
					telemetry = { enable = false },
				},
			},
		})

		vim.lsp.config("pyright", {
			settings = {
				python = {
					analysis = {
						typeCheckingMode = "basic",
						autoSearchPaths = true,
						useLibraryCodeForTypes = true,
					},
				},
			},
		})

		vim.lsp.config("gopls", {
			settings = {
				gopls = {
					analyses = { unusedparams = true, shadow = true },
					staticcheck = true,
					gofumpt = true,
				},
			},
		})

		vim.lsp.config("clangd", {
			cmd = { "clangd", "--background-index", "--clang-tidy", "--header-insertion=iwyu" },
		})

		vim.lsp.config("rust_analyzer", {
			settings = {
				["rust-analyzer"] = {
					checkOnSave = true,
					check = { command = "clippy" },
					cargo = { allFeatures = true },
				},
			},
		})

		vim.lsp.config("jdtls", {
			settings = {
				java = {
					signatureHelp = { enabled = true },
					completion = { favoriteStaticMembers = { "org.junit.Assert.*" } },
				},
			},
		})

		-- System-provided servers are not tracked by Mason, so enable them
		-- explicitly (Mason-managed servers are enabled automatically).
		vim.lsp.enable({ "jdtls", "clangd" })

		vim.api.nvim_create_autocmd("LspAttach", {
			callback = function(event)
				local map = vim.keymap.set
				local opts = { buffer = event.buf, silent = true }

				-- Navigation
				-- gd, gD, gr, gI, gy are mapped via Snacks picker in lua/plugins/snacks.lua.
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

		-- Lightbulb indicator: tracks whether a line has LSP code actions
		-- (fixes) available, shown in virtual_text next to diagnostics.
		local code_action_lines = {}

		local function refresh_diagnostics(bufnr)
			if not vim.api.nvim_buf_is_valid(bufnr) then
				return
			end
			vim.diagnostic.show(nil, bufnr)
		end

		local function request_code_actions(bufnr, lnum)
			local clients = vim.lsp.get_clients({ bufnr = bufnr, method = "textDocument/codeAction" })
			if #clients == 0 then
				code_action_lines[bufnr] = code_action_lines[bufnr] or {}
				code_action_lines[bufnr][lnum] = false
				refresh_diagnostics(bufnr)
				return
			end

			local line = vim.api.nvim_buf_get_lines(bufnr, lnum, lnum + 1, false)[1] or ""
			local end_col = #line
			local lsp_diags = {}
			for _, diagnostic in ipairs(vim.diagnostic.get(bufnr, { lnum = lnum })) do
				if diagnostic.user_data and diagnostic.user_data.lsp then
					table.insert(lsp_diags, diagnostic.user_data.lsp)
				end
			end

			local pending = #clients
			local has_action = false
			for _, client in ipairs(clients) do
				local params = vim.lsp.util.make_given_range_params({ lnum, 0 }, { lnum, end_col }, bufnr, client.offset_encoding)
				params.context = { diagnostics = lsp_diags }
				client:request("textDocument/codeAction", params, function(err, result)
					if not err and result and #result > 0 then
						has_action = true
					end
					pending = pending - 1
					if pending == 0 then
						vim.schedule(function()
							code_action_lines[bufnr] = code_action_lines[bufnr] or {}
							code_action_lines[bufnr][lnum] = has_action
							refresh_diagnostics(bufnr)
						end)
					end
				end, bufnr)
			end
		end

		local function refresh_lightbulbs(bufnr)
			bufnr = bufnr or vim.api.nvim_get_current_buf()
			if not vim.api.nvim_buf_is_valid(bufnr) or vim.bo[bufnr].buftype ~= "" then
				return
			end
			local diagnostics = vim.diagnostic.get(bufnr)
			local seen = {}
			for _, diagnostic in ipairs(diagnostics) do
				if not seen[diagnostic.lnum] then
					seen[diagnostic.lnum] = true
					request_code_actions(bufnr, diagnostic.lnum)
				end
			end
		end

		vim.api.nvim_create_autocmd({ "DiagnosticChanged", "CursorHold", "LspAttach" }, {
			callback = function(event)
				refresh_lightbulbs(event.buf)
			end,
		})
		vim.api.nvim_create_autocmd("BufWipeout", {
			callback = function(event)
				code_action_lines[event.buf] = nil
			end,
		})

		local function has_code_action(diagnostic)
			local lines = code_action_lines[diagnostic.bufnr]
			return lines ~= nil and lines[diagnostic.lnum] == true
		end

		vim.diagnostic.config({
			virtual_text = {
				prefix = function(diagnostic)
					local icons = {
						[vim.diagnostic.severity.ERROR] = " ",
						[vim.diagnostic.severity.WARN] = " ",
						[vim.diagnostic.severity.INFO] = " ",
						[vim.diagnostic.severity.HINT] = "󰌶 ",
					}
					local icon = icons[diagnostic.severity] or ""
					if has_code_action(diagnostic) then
						return " " .. icon
					end
					return icon
				end,
			},
			underline = true,
			signs = {
				text = {
					[vim.diagnostic.severity.ERROR] = " ",
					[vim.diagnostic.severity.WARN] = " ",
					[vim.diagnostic.severity.INFO] = " ",
					[vim.diagnostic.severity.HINT] = "󰌶 ",
				},
				texthl = {
					[vim.diagnostic.severity.ERROR] = "DiagnosticSignError",
					[vim.diagnostic.severity.WARN] = "DiagnosticSignWarn",
					[vim.diagnostic.severity.INFO] = "DiagnosticSignInfo",
					[vim.diagnostic.severity.HINT] = "DiagnosticSignHint",
				},
				numhl = {
					[vim.diagnostic.severity.ERROR] = "DiagnosticLineNrError",
					[vim.diagnostic.severity.WARN] = "DiagnosticLineNrWarn",
					[vim.diagnostic.severity.INFO] = "DiagnosticLineNrInfo",
					[vim.diagnostic.severity.HINT] = "DiagnosticLineNrHint",
				},
			},
			update_in_insert = false,
		})
	end,
}
