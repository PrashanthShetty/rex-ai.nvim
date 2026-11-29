local M = {}

---Resolve relative file path for normal buffers and common file explorers.
---@return string
function M.get_path()
	local ft = vim.bo.filetype
	if ft == "oil" then
		local ok, oil = pcall(require, "oil")
		if ok then
			local entry = oil.get_cursor_entry()
			local dir = oil.get_current_dir()
			if entry and dir then
				return vim.fn.fnamemodify(dir .. entry.name, ":.")
			end
		end
	elseif ft == "neo-tree" then
		local ok, manager = pcall(require, "neo-tree.sources.manager")
		if ok then
			local state = manager.get_state("filesystem")
			local node = state and state.tree and state.tree:get_node()
			if node and node.path then
				return vim.fn.fnamemodify(node.path, ":.")
			end
		end
	elseif ft == "NvimTree" then
		local ok, api = pcall(require, "nvim-tree.api")
		if ok then
			local node = api.tree.get_node_under_cursor()
			if node and node.absolute_path then
				return vim.fn.fnamemodify(node.absolute_path, ":.")
			end
		end
	elseif ft == "minifiles" then
		local ok, mf = pcall(require, "mini.files")
		if ok then
			local entry = mf.get_fs_entry()
			if entry and entry.path then
				return vim.fn.fnamemodify(entry.path, ":.")
			end
		end
	elseif ft == "snacks_picker_list" then
		local ok, snacks = pcall(require, "snacks")
		if ok and snacks.picker then
			local pickers = snacks.picker.get({ source = "explorer" })
			local picker = pickers and pickers[1]
			local item = picker and picker:current()
			local path = item and (item.file or item.path)
			if path and path ~= "" then
				return vim.fn.fnamemodify(path, ":.")
			end
		end
	end
	return vim.fn.expand("%:.")
end

---Extract the exact visually selected text without modifying any registers.
---@return string text
---@return string region_type
---@return integer start_line
---@return integer end_line
function M.get_visual_selection()
	local mode = vim.fn.mode()
	local is_visual = (mode == "v" or mode == "V" or mode == "\22")
	local p1, p2, region_type

	if is_visual then
		p1 = vim.fn.getpos("v")
		p2 = vim.fn.getpos(".")
		region_type = mode
	else
		p1 = vim.fn.getpos("'<")
		p2 = vim.fn.getpos("'>")
		region_type = vim.fn.visualmode()
		if region_type == "" then
			region_type = "v"
		end
	end

	local lines = vim.fn.getregion(p1, p2, { type = region_type })
	local start_line = math.min(p1[2], p2[2])
	local end_line = math.max(p1[2], p2[2])

	if is_visual then
		vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes("<Esc>", true, false, true), "nx", false)
	end

	return table.concat(lines, "\n"), region_type, start_line, end_line
end

---Build context text to send to the AI panel for `kind` ("file" | "selection" | "this").
---@param kind "file"|"selection"|"this"
---@param opts? { visual?: boolean }
---@return string|nil
function M.build_message(kind, opts)
	opts = opts or {}

	if kind == "file" then
		local file = M.get_path()
		if file == "" then
			return nil
		end
		return string.format("@%s ", file)
	elseif kind == "selection" then
		local text = M.get_visual_selection()
		if not text or text == "" then
			return nil
		end
		return text
	elseif kind == "this" then
		local mode = vim.fn.mode()
		local is_visual = opts.visual or (mode == "v" or mode == "V" or mode == "\22")
		if is_visual then
			local text, region_type, s, e = M.get_visual_selection()
			if region_type == "V" then
				local file = M.get_path()
				if file == "" then
					return nil
				end
				return (s == e) and string.format("@%s:%d ", file, s) or string.format("@%s:%d-%d ", file, s, e)
			end
			if not text or text == "" then
				return nil
			end
			return text
		end

		local file = M.get_path()
		if file == "" then
			return nil
		end
		return string.format("@%s:%d ", file, vim.fn.line("."))
	end

	return nil
end

return M
