-- ==========================================================================
-- CSVVIEW (табличное отображение CSV/TSV)
-- ==========================================================================
-- Показывает CSV/TSV как таблицу с вертикальными разделителями, выравниванием
-- колонок и закреплённой шапкой, не изменяя содержимое файла.
local colors = require("config.foot_theme")

return {
	"hat0uma/csvview.nvim",
	ft = { "csv", "tsv" },
	cmd = { "CsvViewEnable", "CsvViewDisable", "CsvViewToggle", "CsvViewInfo" },

	opts = {
		parser = {
			delimiter = {
				ft = { csv = ",", tsv = "\t" },
				fallbacks = { ",", "\t", ";", "|" },
			},
		},
		view = {
			display_mode = "border",
			min_column_width = 3,
			spacing = { left = 1, right = 1 },
			header_lnum = true,
			sticky_header = {
				enabled = true,
				separator = "─",
			},
			sticky_columns = { enabled = false },
		},
		keymaps = {
			textobject_field_inner = { "if", mode = { "o", "x" } },
			textobject_field_outer = { "af", mode = { "o", "x" } },
			jump_next_field_end = { "<Tab>", mode = { "n", "v" } },
			jump_prev_field_end = { "<S-Tab>", mode = { "n", "v" } },
			jump_next_row = { "<Enter>", mode = { "n", "v" } },
			jump_prev_row = { "<S-Enter>", mode = { "n", "v" } },
		},
	},

	config = function(_, opts)
		local csvview = require("csvview")
		csvview.setup(opts)

		-- Палитра foot: разделители синим, шапка выделена.
		vim.api.nvim_set_hl(0, "CsvViewDelimiter", { fg = colors.blue, bg = "NONE" })
		vim.api.nvim_set_hl(0, "CsvViewStickyHeaderSeparator", { fg = colors.blue, bg = "NONE" })
		vim.api.nvim_set_hl(0, "CsvViewHeaderLine", { fg = colors.yellow, bg = "NONE", bold = true })

		-- Автовключение табличного вида для CSV/TSV (включая текущий буфер,
		-- который уже открыт к моменту загрузки плагина по FileType).
		local function enable_if_csv(bufnr)
			local filetype = vim.bo[bufnr].filetype
			if (filetype == "csv" or filetype == "tsv") and not csvview.is_enabled(bufnr) then
				csvview.enable(bufnr)
			end
		end

		if vim.api.nvim_buf_is_valid(0) then
			enable_if_csv(0)
		end

		vim.api.nvim_create_autocmd("FileType", {
			pattern = { "csv", "tsv" },
			callback = function(event)
				enable_if_csv(event.buf)
			end,
		})
	end,
}
