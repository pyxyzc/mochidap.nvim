-- SPDX-License-Identifier: GPL-3.0-only

local M = {}

local function dependency(module, name)
	if
		package.loaded[module]
		or vim.api.nvim_get_runtime_file("lua/" .. module .. ".lua", false)[1]
		or vim.api.nvim_get_runtime_file("lua/" .. module .. "/init.lua", false)[1]
	then
		vim.health.ok(name)
	else
		vim.health.error("Install " .. name .. " and load it before mochidap.nvim.")
	end
end

function M.check()
	local health = vim.health
	health.start("MochiDap interface")
	if vim.fn.has("nvim-0.12") == 0 then
		health.error("Neovim 0.12 or newer is required.")
		return
	end
	dependency("dap", "nvim-dap")
	dependency("nio", "nvim-nio")
	dependency("dapui", "nvim-dap-ui")

	local mochi = require("mochidap")
	local config = mochi.get_config()
	if not config then
		health.info("Run require('mochidap').setup() to check configured presets.")
		return
	end
	health.ok("Active profile: " .. mochi.get_profile())
	if config.virtual_text then
		dependency("nvim-dap-virtual-text", "nvim-dap-virtual-text")
	end

	health.start("MochiDap presets")
	if not config.cpp and not config.python then
		health.info("Using your own DAP configurations.")
	end
	if config.cpp then
		local adapter = require("dap").adapters.codelldb
		local exe = type(adapter) == "table"
			and adapter.executable
			and adapter.executable.command
		if not exe then
			health.info("Custom CodeLLDB adapter.")
		elseif vim.fn.executable(exe) == 1 then
			health.ok("CodeLLDB: " .. exe)
		else
			health.warn("Install codelldb with Mason or put codelldb on PATH.")
		end
	end
	if config.python then
		dependency("dap-python", "nvim-dap-python")
		local python = require("mochidap.python").executable()
		if vim.fn.executable(python) == 1 then
			health.ok("Python preset executable: " .. vim.fn.exepath(python))
			health.info("The interpreter used by the adapter needs debugpy.")
		else
			health.warn("Install debugpy with Mason or in your Python environment.")
		end
	end
end

return M
