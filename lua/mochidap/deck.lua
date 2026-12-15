-- SPDX-License-Identifier: GPL-3.0-only

local api = vim.api
local M = {}

local LABELS = {
	scopes = "Scopes",
	stacks = "Stacks",
	watches = "Expressions",
	breakpoints = "Breakpoints",
}

local EXCLUDED = {
	NvimTree = true,
	notify = true,
	packer = true,
	qf = true,
	diff = true,
	fugitive = true,
	fugitiveblame = true,
	trouble = true,
	toggleterm = true,
	help = true,
	man = true,
	noice = true,
	["dap-repl"] = true,
}

local panels, preferred_window
local index = 1
local deck_win, code_win
local deck_buf, code_buf
local saved_options = {}
local PANEL_OPTIONS = {
	list = false,
	number = false,
	relativenumber = false,
	signcolumn = "auto",
	spell = false,
	winfixwidth = true,
	wrap = false,
	winhighlight = "Normal:DapUINormal,EndOfBuffer:DapUIEndOfBuffer",
}

local function is_code_window(win)
	if
		not win
		or not api.nvim_win_is_valid(win)
		or api.nvim_win_get_tabpage(win) ~= api.nvim_get_current_tabpage()
	then
		return false
	end
	local cfg = api.nvim_win_get_config(win)
	local buf = api.nvim_win_get_buf(win)
	local ft = vim.bo[buf].filetype
	return cfg.relative == ""
		and not cfg.external
		and cfg.focusable
		and vim.bo[buf].buftype == ""
		and not EXCLUDED[ft]
		and not vim.startswith(ft, "dapui_")
end

local function find_code_window()
	if preferred_window then
		local preferred = preferred_window()
		if is_code_window(preferred) then
			return preferred
		end
	end
	local current = api.nvim_get_current_win()
	if is_code_window(current) then
		return current
	end
	for _, win in ipairs(api.nvim_tabpage_list_wins(0)) do
		if is_code_window(win) then
			return win
		end
	end
end

local function winbar()
	local parts = { "%#WinBar# DAP: %*" }
	for i, id in ipairs(panels) do
		local label = LABELS[id]
		parts[#parts + 1] = i == index and ("%#TabLineSel#[" .. label .. "]%*")
			or ("%#TabLine#" .. label .. "%*")
	end
	return table.concat(parts, " ") .. "%=%#Comment#Tab/Shift-Tab%*"
end

local function release()
	if deck_win and api.nvim_win_is_valid(deck_win) then
		local opts = vim.wo[deck_win]
		for name, value in pairs(PANEL_OPTIONS) do
			if opts[name] == value then
				opts[name] = saved_options[name]
			end
		end
		if opts.winbar == winbar() then
			opts.winbar = saved_options.winbar
		end
	end
	deck_win, code_win, deck_buf, code_buf = nil, nil, nil, nil
end

function M.is_open()
	if not deck_win or not api.nvim_win_is_valid(deck_win) then
		return false
	end
	-- A user can open a file in the panel split. It is now an editing window.
	if api.nvim_win_get_buf(deck_win) ~= deck_buf then
		release()
		return false
	end
	return true
end

local function balance()
	if not M.is_open() or not is_code_window(code_win) or deck_win == code_win then
		return
	end
	local total = api.nvim_win_get_width(deck_win) + api.nvim_win_get_width(code_win)
	local left = math.floor(total / 2)
	api.nvim_win_set_width(deck_win, left)
	api.nvim_win_set_width(code_win, total - left)
end

local function panel_buffer()
	local element = require("dapui").elements[panels[index]]
	local buf = element.buffer()
	if not vim.b[buf].mochidap_keys then
		vim.keymap.set(
			"n",
			"<Tab>",
			M.next_panel,
			{ buffer = buf, silent = true, desc = "debug: Next panel" }
		)
		vim.keymap.set(
			"n",
			"<S-Tab>",
			M.prev_panel,
			{ buffer = buf, silent = true, desc = "debug: Previous panel" }
		)
		vim.b[buf].mochidap_keys = true
	end
	return buf, element
end

local function move(delta)
	if not M.is_open() then
		return
	end
	index = (index - 1 + delta) % #panels + 1
	local buf, element = panel_buffer()
	deck_buf = buf
	api.nvim_win_set_buf(deck_win, buf)
	vim.wo[deck_win].winbar = winbar()
	element.render()
end

function M.next_panel()
	move(1)
end

function M.prev_panel()
	move(-1)
end

function M.open()
	if M.is_open() then
		return
	end
	code_win = find_code_window()
	if not code_win then
		return
	end
	code_buf = api.nvim_win_get_buf(code_win)
	deck_buf = panel_buffer()
	deck_win = api.nvim_open_win(deck_buf, false, { split = "left", win = code_win })
	local opts = vim.wo[deck_win]
	saved_options.winbar = vim.wo[code_win].winbar
	for name, value in pairs(PANEL_OPTIONS) do
		saved_options[name] = vim.wo[code_win][name]
		opts[name] = value
	end
	opts.winbar = winbar()
	balance()
end

function M.close()
	if not M.is_open() then
		return
	end
	local win, source = deck_win, code_buf
	local tab = api.nvim_win_get_tabpage(win)
	-- After :only, closing the last normal split would fail or close the tab.
	local last = true
	for _, other in ipairs(api.nvim_tabpage_list_wins(tab)) do
		if other ~= win and api.nvim_win_get_config(other).relative == "" then
			last = false
			break
		end
	end
	release()
	if last then
		if not api.nvim_buf_is_valid(source) then
			source = api.nvim_create_buf(true, false)
		end
		api.nvim_win_set_buf(win, source)
	else
		api.nvim_win_close(win, false)
	end
end

function M.setup(ids, code_window)
	assert(vim.islist(ids) and #ids > 0, "panels must be a non-empty list")
	local seen = {}
	for _, id in ipairs(ids) do
		assert(
			LABELS[id] and not seen[id],
			"Unknown or duplicate panel: " .. tostring(id)
		)
		seen[id] = true
	end
	panels, preferred_window = ids, code_window

	local group = api.nvim_create_augroup("MochiDapDeck", { clear = true })
	api.nvim_create_autocmd("BufWinEnter", {
		group = group,
		callback = function()
			if
				deck_win
				and api.nvim_get_current_win() == deck_win
				and api.nvim_win_get_buf(deck_win) ~= deck_buf
			then
				release()
			end
		end,
	})
	api.nvim_create_autocmd({ "WinNew", "WinClosed", "VimResized" }, {
		group = group,
		callback = function()
			if M.is_open() then
				vim.schedule(balance)
			end
		end,
	})
end

return M
