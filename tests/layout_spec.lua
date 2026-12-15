-- SPDX-License-Identifier: GPL-3.0-only

local mochi = require("mochidap")
local dap = require("dap")

local function window(ft)
	for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
		if vim.bo[vim.api.nvim_win_get_buf(win)].filetype == ft then
			return win
		end
	end
end

describe("custom debug layouts", function()
	it("rejects duplicate panels before registering the UI", function()
		assert.has_error(function()
			mochi.setup({ panels = { "stacks", "stacks" } })
		end)
		assert.is_nil(dap.listeners.after.event_initialized.mochidap)
	end)

	it("allows manual controls, custom panels and a preferred code window", function()
		local preferred = vim.api.nvim_get_current_win()
		vim.cmd("rightbelow vsplit")
		vim.o.splitright = true
		mochi.setup({
			auto_open = false,
			auto_close = false,
			profile = "vscode",
			console = { height = 6 },
			panels = { "watches", "stacks" },
			code_window = function()
				return preferred
			end,
		})
		assert.is_nil(dap.listeners.after.event_initialized.mochidap)
		assert.is_nil(dap.listeners.before.disconnect.mochidap)
		assert.equals("vscode", mochi.get_profile())
		mochi.set_profile("mochi")
		assert.is_nil(window("dapui_console"))
		mochi.toggle_ui()
		local panel = assert(window("dapui_watches"))
		assert.equals(0, vim.api.nvim_win_get_position(panel)[2])
		assert.equals(6, vim.api.nvim_win_get_height(window("dapui_console")))
		mochi.next_panel()
		assert.equals(panel, window("dapui_stacks"))
		mochi.next_panel()
		assert.equals(panel, window("dapui_watches"))
		mochi.toggle_console()
		assert.is_nil(window("dapui_console"))
		mochi.resize_console(-100)
		assert.equals(4, vim.api.nvim_win_get_height(window("dapui_console")))
		mochi.toggle_ui()
		assert.equals(2, #vim.api.nvim_tabpage_list_wins(0))
		assert.is_true(vim.api.nvim_win_is_valid(preferred))
	end)
end)
