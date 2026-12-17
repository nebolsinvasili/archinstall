-- ==========================================================================
-- DATA FILES (JSON)
-- ==========================================================================
-- Formatting and display tweaks for JSON-like files:
--   * JSON/JSONC/JSON5 — formatting via prettier (Mason) or jq fallback.
--   * No quote concealing, so JSON keys/values stay readable.
-- CSV/TSV are handled by csvview.nvim (tabular display).
local M = {}

local JSON_FILETYPES = { "json", "jsonc", "json5" }

--- Find a formatter executable in PATH or in Mason's bin directory.
---@param name string
---@return string|nil
local function find_executable(name)
	if vim.fn.executable(name) == 1 then
		return name
	end
	local mason_path = vim.fn.stdpath("data") .. "/mason/bin/" .. name
	if vim.fn.executable(mason_path) == 1 then
		return mason_path
	end
	return nil
end

--- Run a command with stdin and return its stdout on success.
---@param cmd string[]
---@param input string
---@return string|nil
local function run(cmd, input)
	local ok, result = pcall(function()
		return vim.system(cmd, { stdin = input, text = true }):wait()
	end)
	if not ok then
		vim.notify("Ошибка запуска форматтера: " .. tostring(result), vim.log.levels.ERROR)
		return nil
	end
	if result.code ~= 0 then
		local err = (result.stderr or ""):gsub("%s+$", "")
		vim.notify("Ошибка форматирования: " .. err, vim.log.levels.ERROR)
		return nil
	end
	return result.stdout
end

--- Format a JSON/JSONC/JSON5 buffer via prettier, falling back to jq.
---@param bufnr integer
local function format_json(bufnr)
	local filetype = vim.bo[bufnr].filetype
	local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
	local input = table.concat(lines, "\n") .. "\n"
	local output

	local prettier = find_executable("prettier")
	if prettier then
		-- print-width 0 expands compact JSON into one item per line.
		output = run({ prettier, "--stdin-filepath", "buffer." .. filetype, "--print-width", "0" }, input)
	elseif filetype == "json" and find_executable("jq") then
		output = run({ find_executable("jq"), "." }, input)
	end

	if not output then
		vim.notify("Не найден форматтер для JSON (prettier или jq)", vim.log.levels.WARN)
		return
	end

	output = output:gsub("\n$", "")
	vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, vim.split(output, "\n", { plain = true }))
end

function M.setup()
	-- Disable quote concealing in the built-in JSON syntax as well.
	vim.g.vim_json_conceal = 0
	vim.g.vim_json_syntax_conceal = 0

	vim.api.nvim_create_autocmd("FileType", {
		pattern = JSON_FILETYPES,
		callback = function(event)
			-- Keep quotes visible in JSON (global conceallevel is 2 for markdown).
			if not vim.w._datafiles_saved_conceallevel then
				vim.w._datafiles_saved_conceallevel = vim.wo.conceallevel
			end
			vim.wo.conceallevel = 0
			vim.keymap.set("n", "<leader>lf", function()
				format_json(event.buf)
			end, { buffer = event.buf, desc = "Форматировать JSON" })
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
