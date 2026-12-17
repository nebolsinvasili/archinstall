-- ==========================================================================
-- BLOCK TYPES
-- ==========================================================================
-- Shared tree-sitter node types for functions/loops. Used by indent guides,
-- folding and block navigation keymaps.
local M = {}

M.types = {
	lua = {
		"function_declaration",
		"function_definition",
		"do_statement",
		"if_statement",
		"for_statement",
		"for_in_statement",
		"while_statement",
		"repeat_statement",
	},
	python = {
		"function_definition",
		"class_definition",
		"if_statement",
		"for_statement",
		"while_statement",
		"try_statement",
		"with_statement",
	},
	javascript = {
		"function_declaration",
		"function_expression",
		"arrow_function",
		"if_statement",
		"for_statement",
		"for_in_statement",
		"while_statement",
		"try_statement",
		"class_declaration",
	},
	typescript = {
		"function_declaration",
		"function_expression",
		"arrow_function",
		"if_statement",
		"for_statement",
		"for_in_statement",
		"while_statement",
		"try_statement",
		"class_declaration",
	},
	bash = {
		"function_definition",
		"if_statement",
		"for_statement",
		"while_statement",
		"case_statement",
	},
	rust = {
		"function_item",
		"if_expression",
		"for_expression",
		"while_expression",
		"loop_expression",
		"match_expression",
	},
	c = {
		"function_definition",
		"if_statement",
		"for_statement",
		"while_statement",
	},
	cpp = {
		"function_definition",
		"if_statement",
		"for_statement",
		"while_statement",
	},
}

local FALLBACK_PATTERNS = {
	"function",
	"loop",
	"for_",
	"while_",
	"if_statement",
	"if_expression",
	"class_",
	"do_statement",
	"try_",
}

function M.is_block(node, ft)
	if not node then
		return false
	end
	local node_type = node:type()
	local types = M.types[ft]
	if types then
		return vim.tbl_contains(types, node_type)
	end
	for _, pattern in ipairs(FALLBACK_PATTERNS) do
		if node_type:find(pattern, 1, true) then
			return true
		end
	end
	return false
end

function M.node_at_cursor()
	local ok, node = pcall(vim.treesitter.get_node)
	if not ok then
		return nil
	end
	return node
end

function M.current(node)
	node = node or M.node_at_cursor()
	local ft = vim.bo.filetype
	while node do
		if M.is_block(node, ft) then
			return node
		end
		node = node:parent()
	end
	return nil
end

function M.parent_of(node)
	if not node then
		return nil
	end
	local ft = vim.bo.filetype
	node = node:parent()
	while node do
		if M.is_block(node, ft) then
			return node
		end
		node = node:parent()
	end
	return nil
end

local function find_child(parent, ft)
	for i = 0, parent:child_count() - 1 do
		local child = parent:child(i)
		if M.is_block(child, ft) then
			return child
		end
		local nested = find_child(child, ft)
		if nested then
			return nested
		end
	end
	return nil
end

function M.child_of(node)
	if not node then
		return nil
	end
	return find_child(node, vim.bo.filetype)
end

return M
