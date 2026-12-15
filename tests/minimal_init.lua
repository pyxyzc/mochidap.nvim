-- SPDX-License-Identifier: GPL-3.0-only

vim.g.mapleader = " "
vim.o.loadplugins = false
vim.o.swapfile = false

-- Keep Neovim's bundled parsers and ftplugins, but exclude the user's config.
local config = vim.fn.stdpath("config")
vim.opt.runtimepath:remove({ config, config .. package.config:sub(1, 1) .. "after" })
vim.opt.runtimepath:prepend(vim.fn.getcwd())

for _, name in ipairs({ "nvim-nio", "nvim-dap", "nvim-dap-ui" }) do
	local path = vim.fs.joinpath(vim.fn.stdpath("data"), "lazy", name)
	assert(vim.fn.isdirectory(path) == 1, "Missing test dependency: " .. path)
	vim.opt.runtimepath:prepend(path)
end
