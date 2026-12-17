-- ==========================================================================
-- STATUSLINE (lualine)
-- ==========================================================================
-- Colors are taken from the foot terminal palette (lua/config/foot_theme.lua).
-- Section separators are full blocks so section edges stay square.
local colors = require("config.foot_theme")

local theme = {
	normal = {
		a = { bg = colors.blue, fg = colors.bg, gui = "bold" },
		b = { bg = colors.black, fg = colors.white },
		c = { bg = "NONE", fg = colors.fg },
	},
	insert = {
		a = { bg = colors.green, fg = colors.bg, gui = "bold" },
		b = { bg = colors.black, fg = colors.white },
		c = { bg = "NONE", fg = colors.fg },
	},
	visual = {
		a = { bg = colors.yellow, fg = colors.bg, gui = "bold" },
		b = { bg = colors.black, fg = colors.white },
		c = { bg = "NONE", fg = colors.fg },
	},
	replace = {
		a = { bg = colors.red, fg = colors.bg, gui = "bold" },
		b = { bg = colors.black, fg = colors.white },
		c = { bg = "NONE", fg = colors.fg },
	},
	command = {
		a = { bg = colors.magenta, fg = colors.bg, gui = "bold" },
		b = { bg = colors.black, fg = colors.white },
		c = { bg = "NONE", fg = colors.fg },
	},
	terminal = {
		a = { bg = colors.cyan, fg = colors.bg, gui = "bold" },
		b = { bg = colors.black, fg = colors.white },
		c = { bg = "NONE", fg = colors.fg },
	},
	inactive = {
		a = { bg = "NONE", fg = colors.bright_black, gui = "bold" },
		b = { bg = "NONE", fg = colors.bright_black },
		c = { bg = "NONE", fg = colors.bright_black },
	},
}

return {
	"nvim-lualine/lualine.nvim",
	dependencies = { "nvim-tree/nvim-web-devicons" },

	config = function()
		-- Shorten long branch names to the first letter of each word,
		-- e.g. "feat/neovim-transparency" -> "f/n-t".
		local branch_fmt = function(branch)
			if not branch or branch == "" then
				return ""
			end
			if #branch <= 16 then
				return branch
			end
			return (branch:gsub("[^/%-_]+", function(word)
				return word:sub(1, 1)
			end))
		end

		local is_tree = function()
			return vim.bo.filetype == "NvimTree"
		end

		local tree_path = function()
			local ok, api = pcall(require, "nvim-tree.api")
			if not ok then
				return ""
			end
			local node = api.tree.get_node_under_cursor()
			local root = api.tree.get_nodes()
			local path = node and node.absolute_path or (root and root.absolute_path) or vim.fn.expand("%:p")
			return vim.fn.fnamemodify(path, ":~")
		end

		local not_tree = function()
			return not is_tree()
		end

		local blink_visible = true
		local blink_timer = (vim.uv or vim.loop).new_timer()

		local function stop_blink()
			blink_timer:stop()
			blink_visible = true
		end

		local function start_blink()
			blink_visible = true
			blink_timer:start(
				500,
				500,
				vim.schedule_wrap(function()
					blink_visible = not blink_visible
					pcall(function()
						require("lualine").refresh({ place = { "statusline" }, force = true })
					end)
				end)
			)
		end

		vim.api.nvim_create_autocmd("RecordingEnter", { callback = start_blink })
		vim.api.nvim_create_autocmd("RecordingLeave", {
			callback = function()
				stop_blink()
				pcall(function()
					require("lualine").refresh({ place = { "statusline" }, force = true })
				end)
			end,
		})

		-- Macro keys: start recording into q, stop, and replay.
		vim.keymap.set("n", "<leader>mr", "qq", { desc = "Начать запись макроса" })
		vim.keymap.set("n", "<leader>mq", "q", { desc = "Остановить запись макроса" })
		vim.keymap.set("n", "<leader>m@", "@q", { desc = "Выполнить макрос" })

		local recording = function()
			return vim.fn.reg_recording() ~= ""
		end

		local macro_fmt = function()
			if not blink_visible then
				return string.rep(" ", vim.fn.strdisplaywidth(" REC"))
			end
			return " REC"
		end

		-- LSP loading spinner (docker-style braille animation) while any LSP
		-- client has pending progress work.
		local lsp_spinner = { "⠋", "⠙", "⠹", "⠸", "⠼", "⠴", "⠦", "⠧", "⠇", "⠏" }
		local lsp_frame = 1
		local lsp_timer = (vim.uv or vim.loop).new_timer()

		local function lsp_loading_clients()
			local names = {}
			for _, client in ipairs(vim.lsp.get_clients()) do
				local pending = client.progress and client.progress.pending
				if pending and next(pending) ~= nil then
					table.insert(names, client.name)
				end
			end
			return names
		end

		local function refresh_lualine()
			pcall(function()
				require("lualine").refresh({ place = { "statusline" }, force = true })
			end)
		end

		local function stop_lsp_spinner()
			lsp_timer:stop()
			lsp_frame = 1
		end

		local function start_lsp_spinner()
			if lsp_timer:is_active() then
				return
			end
			lsp_timer:start(
				80,
				80,
				vim.schedule_wrap(function()
					lsp_frame = lsp_frame % #lsp_spinner + 1
					if #lsp_loading_clients() == 0 then
						stop_lsp_spinner()
					end
					refresh_lualine()
				end)
			)
		end

		vim.api.nvim_create_autocmd("LspProgress", {
			callback = function()
				if #lsp_loading_clients() > 0 then
					start_lsp_spinner()
				else
					stop_lsp_spinner()
				end
				refresh_lualine()
			end,
		})

		local lsp_loading = function()
			local names = lsp_loading_clients()
			if #names == 0 then
				return ""
			end
			return lsp_spinner[lsp_frame] .. " " .. table.concat(names, " ")
		end

		local has_lsp_loading = function()
			return #lsp_loading_clients() > 0
		end

		require("lualine").setup({
			options = {
				theme = theme,
				component_separators = "|",
				section_separators = { left = "", right = "" },
			},
			sections = {
				lualine_a = { { "mode", separator = {}, padding = { left = 1, right = 1 }, cond = not_tree } },
				lualine_b = {
					{ "branch", icon = " ", fmt = branch_fmt, padding = { left = 1, right = 1 }, cond = not_tree },
					{ "diff", padding = { left = 1, right = 1 }, cond = not_tree },
					{ "diagnostics", padding = { left = 1, right = 1 }, cond = not_tree },
				},
				lualine_c = {
					{ "filename", padding = { left = 1, right = 1 }, cond = not_tree },
					{ tree_path, padding = { left = 1, right = 1 }, cond = is_tree },
				},
				lualine_x = {
					{ lsp_loading, padding = { left = 1, right = 1 }, cond = has_lsp_loading, color = { fg = colors.blue, gui = "bold" } },
					{ macro_fmt, padding = { left = 1, right = 1 }, cond = recording, color = { fg = colors.red, gui = "bold" } },
					{ "filetype", padding = { left = 1, right = 1 }, cond = not_tree },
				},
				lualine_y = {},
				lualine_z = {
					{
						"location",
						separator = {},
						fmt = function(str)
							return vim.trim(str)
						end,
						padding = { left = 1, right = 1 },
						cond = not_tree,
					},
				},
			},
			inactive_sections = {
				lualine_a = { "filename" },
				lualine_b = {},
				lualine_c = {},
				lualine_x = {},
				lualine_y = {},
				lualine_z = { "location" },
			},
			tabline = {},
			winbar = {},
			inactive_winbar = {},
			extensions = {},
		})
	end,
}
