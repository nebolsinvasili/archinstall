-- ==========================================================================
-- DATA FILES (JSON / CSV)
-- ==========================================================================
-- Formatting and display tweaks for structured data files:
--   * JSON/JSONC/JSON5 — formatting via prettier (Mason) or jq fallback.
--   * CSV/TSV — column alignment while keeping the delimiter.
--   * No quote concealing, so JSON keys/values stay readable.
local M = {}

local DATA_FILETYPES = { "json", "jsonc", "json5", "csv", "tsv" }
local JSON_FILETYPES = { json = true, jsonc = true, json5 = true }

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

--- Parse one CSV line into fields, respecting double-quoted values.
---@param line string
---@param delimiter string
---@return string[]
local function parse_csv_line(line, delimiter)
	local fields = {}
	local field = {}
	local in_quotes = false
	local i = 1
	while i <= #line do
		local ch = line:sub(i, i)
		if in_quotes then
			if ch == '"' then
				if line:sub(i + 1, i + 1) == '"' then
					table.insert(field, '"')
					i = i + 1
				else
					in_quotes = false
				end
			else
				table.insert(field, ch)
			end
		elseif ch == '"' then
			in_quotes = true
		elseif ch == delimiter then
			table.insert(fields, table.concat(field))
			field = {}
		else
			table.insert(field, ch)
		end
		i = i + 1
	end
	table.insert(fields, table.concat(field))
	return fields
end

--- Quote a CSV field if it contains the delimiter, quotes or line breaks.
---@param field string
---@param delimiter string
---@return string
local function escape_csv_field(field, delimiter)
	if
		field:find(delimiter, 1, true)
		or field:find('"', 1, true)
		or field:find("\n", 1, true)
		or field:match("^%s")
		or field:match("%s$")
	then
		return '"' .. field:gsub('"', '""') .. '"'
	end
	return field
end

--- Align CSV/TSV columns with spaces, preserving the delimiter.
---@param bufnr integer
local function format_csv(bufnr)
	local filetype = vim.bo[bufnr].filetype
	local delimiter = filetype == "tsv" and "\t" or vim.b[bufnr].csv_delimiter or ","
	if delimiter == "" then
		delimiter = ","
	end

	local lines = vim.api.nvim_buf_get_lines(bufnr, 0, -1, false)
	local rows = {}
	local widths = {}

	for i, line in ipairs(lines) do
		if line ~= "" then
			local fields = parse_csv_line(line, delimiter)
			rows[i] = fields
			for col, field in ipairs(fields) do
				local width = vim.fn.strdisplaywidth(field)
				if not widths[col] or width > widths[col] then
					widths[col] = width
				end
			end
		end
	end

	local out = {}
	for i, line in ipairs(lines) do
		local fields = rows[i]
		if not fields then
			out[i] = line
		else
			local parts = {}
			for col, field in ipairs(fields) do
				local value = escape_csv_field(field, delimiter)
				if col < #fields then
					local pad = widths[col] - vim.fn.strdisplaywidth(value)
					-- Pad the field itself so the delimiter stays aligned.
					value = value .. string.rep(" ", pad)
				end
				table.insert(parts, value)
			end
			out[i] = table.concat(parts, delimiter)
		end
	end

	vim.api.nvim_buf_set_lines(bufnr, 0, -1, false, out)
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

--- Format the current buffer depending on its filetype.
---@param bufnr integer
local function format_buffer(bufnr)
	local filetype = vim.bo[bufnr].filetype
	if JSON_FILETYPES[filetype] then
		format_json(bufnr)
	elseif filetype == "csv" then
		format_csv(bufnr)
	end
end

function M.setup()
	-- Disable quote concealing in the built-in JSON syntax as well.
	vim.g.vim_json_conceal = 0
	vim.g.vim_json_syntax_conceal = 0

	vim.api.nvim_create_autocmd("FileType", {
		pattern = DATA_FILETYPES,
		callback = function(event)
			-- Keep quotes visible in JSON/CSV (global conceallevel is 2 for markdown).
			if not vim.w._datafiles_saved_conceallevel then
				vim.w._datafiles_saved_conceallevel = vim.wo.conceallevel
			end
			vim.wo.conceallevel = 0
			vim.keymap.set("n", "<leader>lf", function()
				format_buffer(event.buf)
			end, { buffer = event.buf, desc = "Форматировать буфер" })
		end,
	})

	-- Restore the previous conceallevel when leaving data buffers.
	vim.api.nvim_create_autocmd("FileType", {
		pattern = "*",
		callback = function()
			if vim.tbl_contains(DATA_FILETYPES, vim.bo.filetype) then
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
