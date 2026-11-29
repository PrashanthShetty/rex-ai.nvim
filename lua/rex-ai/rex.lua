local M = {}

---@return boolean
function M.is_rex()
	if vim.env.REX_SESSION and vim.env.REX_SESSION ~= "" then
		return true
	end
	return (vim.env.TERM_PROGRAM or ""):lower() == "rex"
end

---@return string
function M.bin()
	if vim.env.REX_BIN_DIR and vim.env.REX_BIN_DIR ~= "" then
		return vim.env.REX_BIN_DIR .. "/rex"
	end
	return "rex"
end

---@param args string[]
---@return string out
---@return integer err
function M.exec(args)
	local cmd = vim.list_extend({ M.bin() }, args)
	local out = vim.fn.trim(vim.fn.system(cmd))
	return out, vim.v.shell_error
end

---@param method string
---@param params? table
---@return table|nil decoded
---@return string|nil err_msg
function M.api(method, params)
	local session = vim.env.REX_SESSION
	local args = { "api", "call" }
	if session and session ~= "" then
		vim.list_extend(args, { "-s", session })
	end
	table.insert(args, method)
	if params then
		table.insert(args, vim.json.encode(params))
	end
	local out, err = M.exec(args)
	if err ~= 0 or out == "" then
		return nil, out
	end
	local ok, decoded = pcall(vim.json.decode, out)
	if not ok then
		return nil, out
	end
	return decoded, nil
end

---@param id? string
---@return boolean
function M.block_exists(id)
	if not id or id == "" then
		return false
	end
	local _, err = M.exec({ "block", "inspect", id })
	return err == 0
end

---@param label string
---@param cached_id? string
---@param cached_placed? boolean
---@return string|nil block_id
---@return boolean is_placed
function M.find_block(label, cached_id, cached_placed)
	local res = M.api("session.list_blocks")
	local blocks = res and res.blocks
	if type(blocks) ~= "table" then
		if cached_id and M.block_exists(cached_id) then
			return cached_id, cached_placed == true
		end
		return nil, false
	end

	local by_label = nil
	for _, b in ipairs(blocks) do
		if type(b) == "table" then
			local id = b.block_id
			local placed = b.placement == "placed"
			if cached_id and id == cached_id then
				return id, placed
			end
			if not by_label and b.label == label then
				by_label = { id = id, placed = placed }
			end
		end
	end

	if by_label then
		return by_label.id, by_label.placed
	end

	return nil, false
end

---@param launch string
---@param layout { split: string, pct: integer }
---@param label string
---@param focus boolean
---@param shell? string
---@return string|nil block_id
---@return string|nil err_msg
function M.split(launch, layout, label, focus, shell)
	local split_args = {
		"split",
		"--split=" .. layout.split,
		"--ratio",
		tostring(layout.pct),
		"--label",
		label,
		"--cwd",
		vim.fn.getcwd(),
		"--json",
	}
	if focus == false then
		table.insert(split_args, "--focus=false")
	end
	table.insert(split_args, "--")
	vim.list_extend(split_args, { shell or vim.env.SHELL or "zsh", "-ic", launch })

	local out, err = M.exec(split_args)
	if err ~= 0 then
		return nil, out
	end

	local ok, decoded = pcall(vim.json.decode, out)
	if ok and decoded then
		local block_id = (decoded.block_ids and decoded.block_ids[1]) or decoded.block_id or decoded.id
		if block_id and block_id ~= "" then
			return block_id, nil
		end
	end

	return nil, "unexpected JSON from rex split: " .. out
end

---@param block_id string
---@param anchor_id string
---@param layout { direction: string, move_side: string, before_ratio: number }
---@return boolean ok
---@return string|nil err_msg
function M.move_block(block_id, anchor_id, layout)
	local moved, err_msg = M.api("session.move_block", {
		block_id = block_id,
		anchor_block_id = anchor_id,
		direction = layout.direction,
		side = layout.move_side,
		ratio = layout.before_ratio,
	})
	return moved ~= nil, err_msg
end

---@param block_id string
---@return boolean
function M.detach_block(block_id)
	return M.api("session.detach_block", { block_id = block_id }) ~= nil
end

---@param block_id string
---@return boolean
function M.focus_block(block_id)
	return M.api("session.focus_block", { block_id = block_id }) ~= nil
end

---@param block_id string
function M.close_block(block_id)
	M.exec({ "block", "close", block_id })
end

---@param block_id string
---@param text string
function M.paste(block_id, text)
	local ok = M.api("block.event", {
		block_id = block_id,
		event = {
			type = "paste",
			payload = { text = text },
		},
	})
	if not ok then
		M.exec({ "send", "-b", block_id, "--", text })
	end
end

return M
