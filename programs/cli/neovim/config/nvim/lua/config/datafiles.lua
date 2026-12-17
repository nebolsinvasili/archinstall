-- ==========================================================================
-- DATA FILES (JSON)
-- ==========================================================================
-- Keeps JSON keys/values readable: quotes are not concealed.
-- CSV/TSV are displayed as a table by csvview.nvim.
local M = {}

local JSON_FILETYPES = { "json", "jsonc", "json5" }

function M.setup()
	-- Disable quote concealing in the built-in JSON syntax as well.
	vim.g.vim_json_conceal = 0
	vim.g.vim_json_syntax_conceal = 0

	vim.api.nvim_create_autocmd("FileType", {
		pattern = JSON_FILETYPES,
		callback = function()
			-- Keep quotes visible in JSON (global conceallevel is 2 for markdown).
			if not vim.w._datafiles_saved_conceallevel then
				vim.w._datafiles_saved_conceallevel = vim.wo.conceallevel
			end
			vim.wo.conceallevel = 0
		end,
	})

	-- Restore the previous conceallevel when leaving JSON buffers.
	vim.api.nvim_create_autocmd("FileType", {
		pattern = "*",
		callback = function()
			if vim.tbl_contains(JSON_FILETYPES, vim.bo.filetype) then
				return
			end
			if vim.w._datafiles_saved_conceallevel then
				vim.wo.conceallevel = vim.w._datafiles_saved_conceallevel
				vim.w._datafiles_saved_conceallevel = nil
			end
		end,
	})
end

return M
