---@class RexAI.Tool
---@field cmd string Base command to launch the AI CLI
---@field cont? string Command to continue the latest conversation
---@field resume? string Command to resume a previous conversation

---@class RexAI.IconSpec
---@field icon string Icon glyph
---@field color? string Highlight color name (which-key compatible)

---@class RexAI.KeySpec
---@field [1] string Key sequence (lhs)
---@field [2] string|function Command string (e.g. "<cmd>RexAI toggle<cr>") or Lua callback
---@field mode? string|string[] Vim mode(s) (default "n")
---@field desc? string Human-readable description
---@field icon? string|RexAI.IconSpec Icon for which-key.nvim
---@field ft? string|string[] Filetype(s) for buffer-local mappings

---@class RexAI.Config
---@field width? number Panel size as percentage (1-99) or fraction (0-1); width for left/right, height for top/bottom
---@field side? "left"|"right"|"top"|"bottom" Panel side relative to the Neovim block
---@field label? string Rex block label used to track/rediscover the panel
---@field active? string Key of the active tool in `tools`
---@field startup_delay? number Delay in ms before pasting into a newly spawned panel
---@field shell? string|nil Shell executable used to run tool commands (defaults to $SHELL or "zsh")
---@field tools? table<string, RexAI.Tool> Available AI CLI tools
---@field keys? RexAI.KeySpec[] Optional keymap specs (same format as lazy.nvim `keys`)

local M = {}

local SIDE_SPEC = {
	right = { split = "right", direction = "horizontal", move_side = "after" },
	left = { split = "left", direction = "horizontal", move_side = "before" },
	top = { split = "above", direction = "vertical", move_side = "before" },
	bottom = { split = "below", direction = "vertical", move_side = "after" },
}

---@type RexAI.Config
M.defaults = {
	width = 30,
	side = "right",
	label = "ai-panel",
	active = "agy",
	startup_delay = 600,
	shell = nil,
	tools = {
		agy = {
			cmd = "~/.local/bin/agy",
			cont = "~/.local/bin/agy -c",
			resume = "~/.local/bin/agy --resume",
		},
		claude = {
			cmd = "claude",
			cont = "claude -c",
			resume = "claude -r",
		},
	},
	keys = {},
}

---@type RexAI.Config
M.options = vim.deepcopy(M.defaults)

---Normalize width to an integer percentage in [1, 99].
---Accepts either percentage (1..99) or fraction (0 < n < 1).
---@param value any
---@param fallback? integer
---@return integer
function M.normalize_pct(value, fallback)
	local n = tonumber(value)
	if not n then
		vim.notify("rex-ai: invalid width, falling back to " .. tostring(fallback or 30), vim.log.levels.WARN)
		return fallback or 30
	end
	if n > 0 and n < 1 then
		n = n * 100
	end
	n = math.floor(n + 0.5)
	if n < 1 then
		return 1
	elseif n > 99 then
		return 99
	end
	return n
end

---@param value any
---@param fallback? string
---@return "left"|"right"|"top"|"bottom"
function M.normalize_side(value, fallback)
	local side = type(value) == "string" and value:lower() or nil
	if side and SIDE_SPEC[side] then
		return side
	end
	if value ~= nil then
		vim.notify(
			string.format(
				"rex-ai: invalid side %q (expected left, right, top, or bottom); using '%s'",
				tostring(value),
				fallback or "right"
			),
			vim.log.levels.WARN
		)
	end
	return fallback or "right"
end

---@param opts? RexAI.Config
---@return RexAI.Config
function M.setup(opts)
	opts = opts or {}

	local merged = vim.deepcopy(M.defaults)
	for k, v in pairs(opts) do
		if k == "tools" and type(v) == "table" then
			merged.tools = vim.tbl_deep_extend("force", merged.tools, v)
		else
			merged[k] = v
		end
	end

	merged.width = M.normalize_pct(merged.width, M.defaults.width)
	merged.side = M.normalize_side(merged.side, M.defaults.side)

	if not merged.tools[merged.active] then
		local first = next(merged.tools)
		if first then
			merged.active = first
		end
	end

	M.options = merged
	return M.options
end

---@param override? { side?: string, width?: number }
---@return { split: string, direction: "horizontal"|"vertical", move_side: "before"|"after", pct: integer, before_ratio: number }
function M.layout(override)
	override = override or {}
	local side = override.side ~= nil and M.normalize_side(override.side, M.options.side) or M.options.side
	local pct = override.width ~= nil and M.normalize_pct(override.width, M.options.width) or M.options.width
	local spec = SIDE_SPEC[side] or SIDE_SPEC.right
	local frac = pct / 100
	local before_ratio = (spec.move_side == "before") and frac or (1 - frac)
	return {
		split = spec.split,
		direction = spec.direction,
		move_side = spec.move_side,
		pct = pct,
		before_ratio = before_ratio,
	}
end

return M
