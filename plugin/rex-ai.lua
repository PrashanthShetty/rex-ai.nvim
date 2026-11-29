if vim.g.loaded_rex_ai == 1 then
	return
end
vim.g.loaded_rex_ai = 1

local SUBCOMMANDS = {
	"toggle",
	"open",
	"close",
	"focus",
	"select",
	"resume",
	"continue",
	"send",
}

local SEND_KINDS = { "file", "selection", "this" }
local OPT_KEYS = { "side=", "width=", "focus=", "tool=" }
local SIDES = { "left", "right", "top", "bottom" }
local BOOLS = { "true", "false" }

---@param args string[]
---@param start_idx integer
---@return table
local function parse_kv(args, start_idx)
	local opts = {}
	for i = start_idx, #args do
		local k, v = args[i]:match("^([%w_]+)=(.+)$")
		if k and v then
			if k == "focus" then
				opts.focus = (v == "true" or v == "1")
			elseif k == "width" then
				opts.width = tonumber(v) or v
			else
				opts[k] = v
			end
		end
	end
	return opts
end

vim.api.nvim_create_user_command("RexAI", function(ev)
	local rex_ai = require("rex-ai")
	local sub = ev.fargs[1] or "toggle"

	if sub == "toggle" then
		rex_ai.toggle(parse_kv(ev.fargs, 2))
	elseif sub == "open" then
		rex_ai.open(parse_kv(ev.fargs, 2))
	elseif sub == "close" then
		rex_ai.close()
	elseif sub == "focus" then
		rex_ai.focus(parse_kv(ev.fargs, 2))
	elseif sub == "select" then
		rex_ai.select(parse_kv(ev.fargs, 2))
	elseif sub == "resume" then
		rex_ai.resume(parse_kv(ev.fargs, 2))
	elseif sub == "continue" then
		rex_ai.continue(parse_kv(ev.fargs, 2))
	elseif sub == "send" then
		local kind = ev.fargs[2] or "this"
		local opts = parse_kv(ev.fargs, 3)
		if ev.range > 0 then
			opts.visual = true
		end
		rex_ai.send(kind, opts)
	else
		vim.notify("rex-ai: unknown subcommand '" .. sub .. "'", vim.log.levels.ERROR)
	end
end, {
	nargs = "*",
	range = true,
	desc = "Control the Rex AI side panel",
	complete = function(arg_lead, cmdline)
		local parts = vim.split(cmdline, "%s+", { trimempty = true })
		local trailing_space = cmdline:match("%s$") ~= nil

		if (#parts == 1 and trailing_space) or (#parts == 2 and not trailing_space) then
			return vim.tbl_filter(function(item)
				return vim.startswith(item, arg_lead)
			end, SUBCOMMANDS)
		end

		local sub = parts[2]
		if sub == "send" and ((#parts == 2 and trailing_space) or (#parts == 3 and not trailing_space)) then
			return vim.tbl_filter(function(item)
				return vim.startswith(item, arg_lead)
			end, SEND_KINDS)
		end

		if vim.startswith(arg_lead, "side=") then
			local prefix = "side="
			local val = arg_lead:sub(#prefix + 1)
			return vim.tbl_map(
				function(s)
					return prefix .. s
				end,
				vim.tbl_filter(function(s)
					return vim.startswith(s, val)
				end, SIDES)
			)
		end

		if vim.startswith(arg_lead, "focus=") then
			local prefix = "focus="
			local val = arg_lead:sub(#prefix + 1)
			return vim.tbl_map(
				function(s)
					return prefix .. s
				end,
				vim.tbl_filter(function(s)
					return vim.startswith(s, val)
				end, BOOLS)
			)
		end

		if vim.startswith(arg_lead, "tool=") then
			local prefix = "tool="
			local val = arg_lead:sub(#prefix + 1)
			local tools = vim.tbl_keys(require("rex-ai.config").options.tools or {})
			table.sort(tools)
			return vim.tbl_map(
				function(t)
					return prefix .. t
				end,
				vim.tbl_filter(function(t)
					return vim.startswith(t, val)
				end, tools)
			)
		end

		return vim.tbl_filter(function(item)
			return vim.startswith(item, arg_lead)
		end, OPT_KEYS)
	end,
})
