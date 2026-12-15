-- SPDX-License-Identifier: GPL-3.0-only

local mochi = require("mochidap")
local api = vim.api

local function focus_panel()
	for _, win in ipairs(api.nvim_tabpage_list_wins(0)) do
		if vim.bo[api.nvim_win_get_buf(win)].filetype == "dapui_scopes" then
			api.nvim_set_current_win(win)
			return win
		end
	end
	error("Missing scopes panel")
end

describe("debug window ownership", function()
	before_each(function()
		mochi.setup()
		vim.cmd("enew")
	end)

	after_each(function()
		mochi.close_ui()
		vim.cmd("only!")
		vim.cmd("enew!")
	end)

	it("leaves a repurposed panel and its edits visible", function()
		vim.wo.number = true
		mochi.open_ui()
		local win = focus_panel()
		vim.cmd("enew")
		api.nvim_buf_set_lines(0, 0, -1, false, { "work in progress" })
		local buf = api.nvim_get_current_buf()
		mochi.next_panel()
		mochi.close_ui()
		assert.is_true(api.nvim_win_is_valid(win))
		assert.equals(buf, api.nvim_win_get_buf(win))
		assert.equals("work in progress", api.nvim_buf_get_lines(buf, 0, 1, false)[1])
		assert.is_false(vim.wo[win].winfixwidth)
		assert.is_true(vim.wo[win].number)
		assert.equals("", vim.wo[win].winhighlight)
		api.nvim_buf_delete(buf, { force = true })
	end)

	it("restores the source when the panel is the last split", function()
		local code = api.nvim_get_current_buf()
		api.nvim_buf_set_lines(code, 0, -1, false, { "unsaved source" })
		mochi.open_ui()
		focus_panel()
		vim.cmd("only")
		mochi.close_ui()
		assert.equals(code, api.nvim_get_current_buf())
		assert.is_false(vim.wo.winfixwidth)
		assert.equals("", vim.wo.winbar)
		api.nvim_buf_delete(code, { force = true })
	end)

	it("can close a console opened from a dashboard", function()
		vim.bo.buftype = "nofile"
		vim.bo.filetype = "alpha"
		local dashboard = api.nvim_get_current_win()
		mochi.toggle_ui()
		assert.equals(2, #api.nvim_tabpage_list_wins(0))
		mochi.toggle_ui()
		assert.same({ dashboard }, api.nvim_tabpage_list_wins(0))
	end)
end)
