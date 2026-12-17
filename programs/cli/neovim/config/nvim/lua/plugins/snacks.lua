-- ==========================================================================
-- SNACKS.NVIM (Picker)
-- ==========================================================================
-- Fuzzy picker for files, buffers, grep, git, LSP symbols and diagnostics.
return {
	"folke/snacks.nvim",
	priority = 1000,
	dependencies = {
		"nvim-tree/nvim-web-devicons",
	},

	opts = {
		picker = { enabled = true },
		-- Horizontal terminal at the bottom of the window, toggle with <leader>tt.
		terminal = {
			win = {
				position = "bottom",
				height = 0.3,
				-- Keep the terminal background transparent like the rest of the UI.
				wo = { winbar = "" },
			},
		},
	},

	config = function(_, opts)
		require("snacks").setup(opts)

		local map = vim.keymap.set
		local Snacks = require("snacks")

		-- Main pickers
		map("n", "<leader>fs", function()
			Snacks.picker.smart()
		end, { desc = "Умный поиск файлов" })
		map("n", "<leader>ff", function()
			Snacks.picker.files()
		end, { desc = "Найти файлы" })
		map("n", "<leader>fr", function()
			Snacks.picker.recent()
		end, { desc = "Недавние файлы" })
		map("n", "<leader>,", function()
			Snacks.picker.buffers()
		end, { desc = "Буферы" })
		map("n", "<leader>:", function()
			Snacks.picker.command_history()
		end, { desc = "История команд" })
		map("n", "<leader>fc", function()
			Snacks.picker.files({ cwd = vim.fn.stdpath("config") })
		end, { desc = "Файлы конфигурации" })

		-- Git
		map("n", "<leader>gl", function()
			Snacks.picker.git_log()
		end, { desc = "Git log" })
		map("n", "<leader>gs", function()
			Snacks.picker.git_status()
		end, { desc = "Git status" })
		map("n", "<leader>gd", function()
			Snacks.picker.git_diff()
		end, { desc = "Git diff" })

		-- Search
		map("n", "<leader>sg", function()
			Snacks.picker.grep()
		end, { desc = "Grep по проекту" })
		map("n", "<leader>sb", function()
			Snacks.picker.lines()
		end, { desc = "Строки буфера" })
		map("n", "<leader>sw", function()
			Snacks.picker.grep_word()
		end, { desc = "Grep слово" })
		map("x", "<leader>sw", function()
			Snacks.picker.grep_word()
		end, { desc = "Grep выделение" })

		-- LSP and diagnostics
		map("n", "gd", function()
			Snacks.picker.lsp_definitions()
		end, { desc = "Определение" })
		map("n", "gD", function()
			Snacks.picker.lsp_declarations()
		end, { desc = "Объявление" })
		map("n", "gr", function()
			Snacks.picker.lsp_references()
		end, { desc = "Ссылки", nowait = true })
		map("n", "gI", function()
			Snacks.picker.lsp_implementations()
		end, { desc = "Реализации" })
		map("n", "gy", function()
			Snacks.picker.lsp_type_definitions()
		end, { desc = "Тип" })
		map("n", "<leader>ss", function()
			Snacks.picker.lsp_symbols()
		end, { desc = "Символы LSP" })
		map("n", "<leader>sS", function()
			Snacks.picker.lsp_workspace_symbols()
		end, { desc = "Символы проекта" })
		map("n", "<leader>si", function()
			Snacks.picker.lsp_incoming_calls()
		end, { desc = "Входящие вызовы" })
		map("n", "<leader>so", function()
			Snacks.picker.lsp_outgoing_calls()
		end, { desc = "Исходящие вызовы" })
		map("n", "<leader>sd", function()
			Snacks.picker.diagnostics()
		end, { desc = "Диагностика" })

		-- Terminal (horizontal split at the bottom)
		map("n", "<leader>tt", function()
			Snacks.terminal.toggle()
		end, { desc = "Терминал" })
		local terminal_count = 1
		map("n", "<leader>tT", function()
			terminal_count = terminal_count + 1
			Snacks.terminal.toggle(nil, { count = terminal_count })
		end, { desc = "Новый терминал" })
		map({ "n", "t" }, "<C-/>", function()
			Snacks.terminal.toggle()
		end, { desc = "Терминал" })

		-- Meta
		map("n", '<leader>s"', function()
			Snacks.picker.registers()
		end, { desc = "Регистры" })
		map("n", "<leader>sh", function()
			Snacks.picker.help()
		end, { desc = "Справка" })
		map("n", "<leader>sk", function()
			Snacks.picker.keymaps()
		end, { desc = "Клавиши" })
		map("n", "<leader>su", function()
			Snacks.picker.undo()
		end, { desc = "История изменений" })
		map("n", "<leader>sR", function()
			Snacks.picker.resume()
		end, { desc = "Продолжить поиск" })
	end,
}
