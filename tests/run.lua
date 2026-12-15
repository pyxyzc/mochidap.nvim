-- SPDX-License-Identifier: GPL-3.0-only

local mochi = require("mochidap")
local dap = require("dap")
mochi.setup()
mochi.setup()
assert(mochi.get_profile() == "mochi")
assert(type(dap.listeners.after.event_initialized.mochidap) == "function")
assert(not package.loaded["dap-python"] and not package.loaded["nvim-dap-virtual-text"])
for _, command in ipairs({
	"DapUiProfile",
	"DapUiConsoleToggle",
	"DapUiConsoleGrow",
	"DapUiConsoleShrink",
}) do
	assert(vim.fn.exists(":" .. command) == 2, command)
end

local function window(filetype)
	for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
		if vim.bo[vim.api.nvim_win_get_buf(win)].filetype == filetype then
			return win
		end
	end
end

local code = vim.api.nvim_get_current_win()
dap.listeners.after.event_initialized.mochidap()
assert(vim.api.nvim_get_current_win() == code)
local panel = assert(window("dapui_scopes"))
local console = assert(window("dapui_console"))
assert(vim.api.nvim_win_get_width(console) == vim.o.columns)
assert(
	math.abs(vim.api.nvim_win_get_width(code) - vim.api.nvim_win_get_width(panel)) <= 1
)
vim.api.nvim_set_current_win(panel)
for _, name in ipairs({ "stacks", "watches", "breakpoints", "scopes" }) do
	vim.api.nvim_feedkeys(vim.keycode("<Tab>"), "mtx", false)
	assert(window("dapui_" .. name) == panel, name)
end
vim.api.nvim_feedkeys(vim.keycode("<S-Tab>"), "mtx", false)
assert(window("dapui_breakpoints") == panel)
vim.api.nvim_set_current_win(code)
local height = vim.api.nvim_win_get_height(console)
vim.cmd.DapUiConsoleGrow()
assert(vim.api.nvim_win_get_height(console) == height + 3)
vim.cmd.DapUiConsoleShrink()
assert(vim.api.nvim_win_get_height(console) == height)
vim.cmd("DapUiProfile vscode")
assert(window("dap-repl") and window("dapui_stacks"))
assert(mochi.set_profile("mochi"))
assert(not window("dap-repl") and window("dapui_console"))
dap.listeners.before.event_terminated.mochidap()
assert(#vim.api.nvim_tabpage_list_wins(0) == 1)
assert(vim.api.nvim_get_current_win() == code)
print("mochidap.nvim smoke tests passed")

if arg[1] == "--plenary" then
	vim.opt.runtimepath:append(
		vim.fs.joinpath(vim.fn.stdpath("data"), "lazy", "plenary.nvim")
	)
	require("plenary.test_harness").test_directory("tests", {
		minimal_init = "tests/minimal_init.lua",
	})
end
