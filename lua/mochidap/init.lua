-- SPDX-License-Identifier: GPL-3.0-only

local visuals = require("mochidap.visuals")
local deck = require("mochidap.deck")
local exit = require("mochidap.exit")
local catalog = require("mochidap.catalog")

local M = {
	open_catalog = catalog.open,
	catalog_entries = catalog.entries,
	smart_quit = exit.smart_quit,
	write_quit_all = exit.write_quit_all,
	shutdown = exit.shutdown,
	open_ui = visuals.open_ui,
	close_ui = visuals.close_ui,
	toggle_ui = visuals.toggle_ui,
	toggle_console = visuals.toggle_console,
	resize_console = visuals.resize_console,
	get_profile = visuals.get_profile,
	set_profile = visuals.set_profile,
	next_panel = deck.next_panel,
	prev_panel = deck.prev_panel,
}

local config

---@class MochiDapOptions
---@field profile? "mochi"|"vscode"
---@field panels? string[]
---@field console? { height?: integer }
---@field code_window? fun(): integer?
---@field auto_open? boolean
---@field auto_close? boolean
---@field catalog? fun(view: table) Custom renderer for the DAP catalog.
---@field virtual_text? boolean
---@field python? boolean
---@field cpp? boolean
---@field cleanup? boolean Register quit commands and close sessions before leaving Neovim.

---@param opts? MochiDapOptions
function M.setup(opts)
	if config then
		return
	end
	opts = vim.tbl_deep_extend("force", {
		profile = "mochi",
		panels = { "scopes", "stacks", "watches", "breakpoints" },
		console = { height = 12 },
		auto_open = true,
		auto_close = true,
		virtual_text = false,
		python = false,
		cpp = false,
		cleanup = false,
	}, opts or {})

	assert(opts.profile == "mochi" or opts.profile == "vscode", "Unknown DAP profile")
	vim.validate("catalog", opts.catalog, "function", true)
	vim.validate("code_window", opts.code_window, "function", true)
	for _, name in ipairs({
		"auto_open",
		"auto_close",
		"virtual_text",
		"python",
		"cpp",
		"cleanup",
	}) do
		vim.validate(name, opts[name], "boolean")
	end
	local height = opts.console.height
	assert(
		type(height) == "number" and height >= 4 and height % 1 == 0,
		"console.height must be an integer >= 4"
	)

	if opts.python then
		require("mochidap.python").setup(require("dap"))
	end
	if opts.cpp then
		require("mochidap.cpp").setup(require("dap"))
	end
	visuals.setup(opts)
	catalog.setup(opts.catalog)
	if opts.cleanup then
		exit.setup()
	end
	config = opts
end

function M.get_config()
	return vim.deepcopy(config)
end

return M
