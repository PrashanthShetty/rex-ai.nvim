local Config = require("rex-ai.config")
local Context = require("rex-ai.context")
local Keymaps = require("rex-ai.keymaps")
local Rex = require("rex-ai.rex")

local M = {}

M._block_id = nil
M._is_placed = false

---@return boolean
function M.is_rex()
	return Rex.is_rex()
end

---@param name? string
---@return RexAI.Tool|nil
local function resolve_tool(name)
	local opts = Config.options
	local key = name or opts.active
	local tool = opts.tools and opts.tools[key]
	if not tool then
		vim.notify("rex-ai: unknown tool '" .. tostring(key) .. "'", vim.log.levels.ERROR)
		return nil
	end
	return tool
end

---@return boolean
local function require_rex()
	if not Rex.is_rex() then
		vim.notify("rex-ai: not running inside a Rex terminal session", vim.log.levels.WARN)
		return false
	end
	return true
end

---@return string|nil block_id
---@return boolean is_placed
local function find_panel()
	local id, placed = Rex.find_block(Config.options.label, M._block_id, M._is_placed)
	M._block_id = id
	M._is_placed = placed
	return id, placed
end

---Configure rex-ai.nvim.
---@param opts? RexAI.Config
---@return RexAI.Config
function M.setup(opts)
	local merged = Config.setup(opts)
	Keymaps.apply(merged.keys)
	return merged
end

---Open, re-attach, or focus the AI panel.
---@param cmd_or_opts? string|{ cmd?: string, focus?: boolean, side?: string, width?: number, tool?: string }
---@param focus? boolean Whether to focus the panel (default true)
---@return string|nil block_id
function M.open(cmd_or_opts, focus)
	if not require_rex() then
		return nil
	end

	local call_opts
	if type(cmd_or_opts) == "table" then
		call_opts = cmd_or_opts
	else
		call_opts = { cmd = cmd_or_opts, focus = focus }
	end

	local opts = Config.options
	local layout = Config.layout(call_opts)
	local should_focus = call_opts.focus ~= false
	local block_id, is_placed = find_panel()

	if block_id and not is_placed then
		if call_opts.cmd then
			Rex.close_block(block_id)
			M._block_id = nil
			M._is_placed = false
			block_id = nil
		else
			local anchor = vim.env.REX_BLOCK
			if anchor and anchor ~= "" then
				local moved, move_err = Rex.move_block(block_id, anchor, layout)
				if moved then
					M._is_placed = true
					is_placed = true
				else
					vim.notify("rex-ai: move_block failed: " .. tostring(move_err), vim.log.levels.ERROR)
				end
			end
		end
	end

	if not block_id then
		local launch = call_opts.cmd
		if not launch then
			local tool = resolve_tool(call_opts.tool)
			if not tool then
				return nil
			end
			launch = tool.cont or tool.cmd
		end

		local new_id, split_err = Rex.split(launch, layout, opts.label, should_focus, opts.shell)
		if not new_id then
			vim.notify("rex-ai: split failed: " .. tostring(split_err), vim.log.levels.ERROR)
			return nil
		end

		block_id = new_id
		M._block_id = block_id
		M._is_placed = true
	end

	if should_focus and block_id then
		Rex.focus_block(block_id)
	end

	return block_id
end

---Toggle visibility of the AI panel (detaches without killing the running agent).
---@param opts? { cmd?: string, focus?: boolean, side?: string, width?: number, tool?: string }
function M.toggle(opts)
	if not require_rex() then
		return
	end

	opts = opts or {}
	local block_id, is_placed = find_panel()

	if opts.cmd then
		if block_id then
			Rex.close_block(block_id)
			M._block_id = nil
			M._is_placed = false
		end
		M.open(opts)
		return
	end

	if block_id and is_placed then
		if Rex.detach_block(block_id) then
			M._is_placed = false
		end
	else
		M.open(vim.tbl_extend("keep", opts, { focus = true }))
	end
end

---Focus the AI panel (opens or re-attaches if closed/detached).
---@param opts? { side?: string, width?: number, tool?: string }
function M.focus(opts)
	opts = opts or {}
	M.open(vim.tbl_extend("force", opts, { focus = true }))
end

---Close/kill only the AI panel block.
function M.close()
	if not require_rex() then
		return
	end
	local block_id = find_panel()
	if block_id then
		Rex.close_block(block_id)
	end
	M._block_id = nil
	M._is_placed = false
end

---Restart the AI panel with the active (or specified) tool's resume command.
---@param opts? { side?: string, width?: number, tool?: string, focus?: boolean }
function M.resume(opts)
	opts = opts or {}
	local tool = resolve_tool(opts.tool)
	if not tool then
		return
	end
	M.toggle(vim.tbl_extend("force", opts, { cmd = tool.resume or tool.cmd, focus = opts.focus ~= false }))
end

---Restart the AI panel with the active (or specified) tool's continue command.
---@param opts? { side?: string, width?: number, tool?: string, focus?: boolean }
function M.continue(opts)
	opts = opts or {}
	local tool = resolve_tool(opts.tool)
	if not tool then
		return
	end
	M.toggle(vim.tbl_extend("force", opts, { cmd = tool.cont or tool.cmd, focus = opts.focus ~= false }))
end

---Prompt to switch the active AI CLI tool and relaunch the panel.
---@param opts? { side?: string, width?: number }
function M.select(opts)
	local names = vim.tbl_keys(Config.options.tools or {})
	table.sort(names)
	if #names == 0 then
		vim.notify("rex-ai: no tools configured", vim.log.levels.WARN)
		return
	end

	vim.ui.select(names, { prompt = "Select AI CLI:" }, function(choice)
		if not choice then
			return
		end
		Config.options.active = choice
		local tool = resolve_tool(choice)
		if not tool then
			return
		end
		M.toggle(vim.tbl_extend("force", opts or {}, { cmd = tool.cont or tool.cmd, focus = true }))
	end)
end

---Send context ("file" | "selection" | "this") directly to the AI panel.
---@param kind "file"|"selection"|"this"
---@param opts? { visual?: boolean, side?: string, width?: number, focus?: boolean }
function M.send(kind, opts)
	if not require_rex() then
		return
	end

	opts = opts or {}
	local msg = Context.build_message(kind, opts)
	if not msg or msg == "" then
		return
	end

	local existed = find_panel() ~= nil
	local block_id = M.open(vim.tbl_extend("keep", opts, { focus = true }))
	if block_id then
		if not existed and (Config.options.startup_delay or 0) > 0 then
			vim.cmd(string.format("sleep %dm", Config.options.startup_delay))
		end
		Rex.paste(block_id, msg)
	end
end

return M
