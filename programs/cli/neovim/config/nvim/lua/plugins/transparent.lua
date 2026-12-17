-- ==========================================================================
-- TRANSPARENT BACKGROUND
-- ==========================================================================
-- Removes background colors from Neovim highlight groups so the terminal
-- background shows through. Kept as the only plugin for now.
local env_status, env = pcall(require, "config.user_env")
local is_transparent = env_status and env.config.transparent or true

return {
	{
		"xiyaowong/transparent.nvim",
		enabled = is_transparent,
		-- Do not lazy-load: the plugin must clear highlights on startup.
		lazy = false,
		priority = 1000,
		config = function()
			if is_transparent then
				-- transparent.nvim reads its state from a cache file and defaults
				-- to disabled; enable it explicitly on startup.
				vim.g.transparent_enabled = true
			end

			require("transparent").setup({
				-- table: default groups
				groups = {
					"Normal",
					"NormalNC",
					"Comment",
					"Constant",
					"Special",
					"Identifier",
					"Statement",
					"PreProc",
					"Type",
					"Underlined",
					"Todo",
					"String",
					"Function",
					"Conditional",
					"Repeat",
					"Operator",
					"Structure",
					"LineNr",
					"NonText",
					"SignColumn",
					"CursorLine",
					"CursorLineNr",
					"StatusLine",
					"StatusLineNC",
					"EndOfBuffer",
				},
				-- table: additional groups that should be cleared
				extra_groups = {
					"NormalFloat", -- plugins which have float panel such as Lazy, Mason, LspInfo
					"NvimTreeNormal",
				},
				-- table: groups you don't want to clear
				exclude_groups = {},
				-- function: code to be executed after highlight groups are cleared
				-- Also the user event "TransparentClear" will be triggered
				on_clear = function() end,
			})

			-- BufferLine keeps a transparent fill; lualine sections keep their
			-- colored backgrounds so the mode block stays visible.
			require("transparent").clear_prefix("BufferLine")
		end,
	},
}
