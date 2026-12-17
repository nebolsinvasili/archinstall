-- ==========================================================================
-- USER ENVIRONMENT & GLOBAL CONFIGURATION
-- ==========================================================================
-- lua/config/user_env.lua
-- This module acts as a "source of truth" for user-specific settings.
-- It exports a configuration table used by other parts of the config.

local env = {}

env.config = {
	-- ----------------------------------------------------------------------
	-- Core Setup
	-- ----------------------------------------------------------------------
	mapleader = " ", -- Primary leader key (Space is recommended)
	maplocalleader = "\\", -- Local leader key (often Backslash)

	-- ----------------------------------------------------------------------
	-- UI Preferences
	-- ----------------------------------------------------------------------
	transparent = true, -- Enable transparent background
}

return env
