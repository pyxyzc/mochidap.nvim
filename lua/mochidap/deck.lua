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

function M.is_open()
	return deck_win ~= nil and api.nvim_win_is_valid(deck_win)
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
	local buf = panel_buffer()
	deck_win = api.nvim_open_win(buf, false, { split = "left", win = code_win })
	local opts = vim.wo[deck_win]
	opts.list = false
	opts.number = false
	opts.relativenumber = false
	opts.signcolumn = "auto"
	opts.spell = false
	opts.winfixwidth = true
	opts.wrap = false
	opts.winhighlight = "Normal:DapUINormal,EndOfBuffer:DapUIEndOfBuffer"
	opts.winbar = winbar()
	balance()
end

function M.close()
	if M.is_open() then
		api.nvim_win_close(deck_win, false)
	end
	deck_win, code_win = nil, nil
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
