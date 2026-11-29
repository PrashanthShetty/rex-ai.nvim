local M = {}

local AUGROUP = "rex_ai_keymaps"

---@param specs table[]
local function register_which_key(specs)
	if #specs == 0 then
		return
	end

	local function try_add()
		local ok, wk = pcall(require, "which-key")
		if ok and type(wk.add) == "function" then
			wk.add(specs)
			return true
		end
		return false
	end

	if package.loaded["which-key"] then
		try_add()
		return
	end

	vim.api.nvim_create_autocmd("User", {
		group = AUGROUP,
		pattern = { "LazyLoad", "VeryLazy" },
		callback = function(ev)
			if ev.match == "LazyLoad" and ev.data ~= "which-key.nvim" then
				return
			end
			if try_add() then
				return true
			end
		end,
	})
end

---@param keys? RexAI.KeySpec[]
function M.apply(keys)
	local group = vim.api.nvim_create_augroup(AUGROUP, { clear = true })
	if type(keys) ~= "table" or #keys == 0 then
		return
	end

	local wk_specs = {}

	for _, spec in ipairs(keys) do
		if type(spec) == "table" and type(spec[1]) == "string" and spec[1] ~= "" and spec[2] ~= nil then
			local lhs = spec[1]
			local rhs = spec[2]
			local mode = spec.mode or "n"
			local desc = spec.desc
			local icon = spec.icon
			local ft = spec.ft

			if ft then
				local pattern = type(ft) == "table" and ft or { ft }
				vim.api.nvim_create_autocmd("FileType", {
					group = group,
					pattern = pattern,
					callback = function(ev)
						vim.keymap.set(mode, lhs, rhs, { buffer = ev.buf, desc = desc })
						if (icon or desc) and package.loaded["which-key"] then
							local ok, wk = pcall(require, "which-key")
							if ok and type(wk.add) == "function" then
								wk.add({
									{ lhs, buffer = ev.buf, mode = mode, desc = desc, icon = icon },
								})
							end
						end
					end,
				})
			else
				vim.keymap.set(mode, lhs, rhs, { desc = desc })
				if icon or desc then
					table.insert(wk_specs, {
						lhs,
						mode = mode,
						desc = desc,
						icon = icon,
					})
				end
			end
		end
	end

	register_which_key(wk_specs)
end

return M
