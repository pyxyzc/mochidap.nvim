-- SPDX-License-Identifier: GPL-3.0-only

local M = {}

local deck = require("mochidap.deck")

local console_height = 12
local DEFAULT_PROFILE = "mochi"
local PROFILE_NAMES = { "mochi", "vscode" }

local state = {
	profile = DEFAULT_PROFILE,
	profile_applied = false,
}

local function setup_signs()
	local signs = {
		DapBreakpoint = {
			text = "B",
			texthl = "DiagnosticSignError",
			numhl = "DiagnosticSignError",
		},
		DapBreakpointCondition = {
			text = "C",
			texthl = "DiagnosticSignWarn",
			numhl = "DiagnosticSignWarn",
		},
		DapLogPoint = {
			text = "L",
			texthl = "DiagnosticSignInfo",
			numhl = "DiagnosticSignInfo",
		},
		DapStopped = {
			text = ">",
			texthl = "DiagnosticSignHint",
			linehl = "Visual",
			numhl = "DiagnosticSignHint",
		},
		DapBreakpointRejected = {
			text = "R",
			texthl = "DiagnosticSignWarn",
			numhl = "DiagnosticSignWarn",
		},
	}

	for name, sign in pairs(signs) do
		vim.fn.sign_define(name, sign)
	end
end

local function control_icons()
	return {
		pause = "||",
		play = ">",
		step_into = "->",
		step_over = "=>",
		step_out = "<-",
		step_back = "<<",
		run_last = "R",
		terminate = "[]",
		disconnect = "x",
	}
end

local function profile_layouts(profile)
	if profile == "vscode" then
		return {
			{
				elements = {
					{ id = "scopes", size = 0.45 },
					{ id = "watches", size = 0.20 },
					{ id = "breakpoints", size = 0.15 },
					{ id = "stacks", size = 0.20 },
				},
				size = 42,
				position = "left",
			},
			{
				elements = {
					{ id = "repl", size = 0.5 },
					{ id = "console", size = 0.5 },
				},
				size = console_height,
				position = "bottom",
			},
		}
	end

	return {
		{
			elements = {
				{ id = "console", size = 1.0 },
			},
			size = console_height,
			position = "bottom",
		},
	}
end

local function dapui_config(profile)
	return {
		icons = {
			expanded = "v",
			collapsed = ">",
			current_frame = ">",
		},
		floating = {
			border = "rounded",
			mappings = {
				close = { "q", "<Esc>" },
			},
		},
		layouts = profile_layouts(profile),
		controls = {
			enabled = vim.fn.exists("+winbar") == 1,
			element = profile == "vscode" and "repl" or "console",
			icons = control_icons(),
		},
		render = {
			indent = 1,
			max_type_length = 48,
			max_value_lines = 6,
		},
	}
end

local function ui_is_open()
	if deck.is_open() then
		return true
	end

	local ok, windows = pcall(require, "dapui.windows")
	if not ok then
		return false
	end

	for _, layout in ipairs(windows.layouts or {}) do
		if layout.is_open and layout:is_open() then
			return true
		end
	end

	return false
end

local function valid_profile(profile)
	for _, candidate in ipairs(PROFILE_NAMES) do
		if candidate == profile then
			return true
		end
	end

	return false
end

local function normalize_profile(profile)
	if not profile or profile == "" then
		return DEFAULT_PROFILE
	end

	return string.lower(profile)
end

local function console_layout_index()
	return state.profile == "mochi" and 1 or 2
end

local function profile_completion(arglead)
	return vim.tbl_filter(function(name)
		return vim.startswith(name, string.lower(arglead or ""))
	end, PROFILE_NAMES)
end

function M.open_ui()
	if state.profile == "mochi" then
		require("dapui").open({ layout = 1 })
		deck.open()
	else
		require("dapui").open()
	end
end

function M.close_ui()
	deck.close()
	require("dapui").close()
end

local function apply_profile(profile)
	local normalized = normalize_profile(profile)
	if not valid_profile(normalized) then
		vim.notify(("Unknown DAP UI profile: %s"):format(profile), vim.log.levels.ERROR)
		return false
	end

	if state.profile_applied and state.profile == normalized then
		return true
	end

	local dapui = require("dapui")
	local was_open = ui_is_open()
	if was_open then
		M.close_ui()
	end

	dapui.setup(dapui_config(normalized))

	state.profile = normalized
	state.profile_applied = true

	if was_open then
		M.open_ui()
	end

	return true
end

local function ensure_dapui_command()
	if vim.fn.exists(":DapUiProfile") == 0 then
		vim.api.nvim_create_user_command("DapUiProfile", function(opts)
			local profile = normalize_profile(opts.args)
			if opts.args == "" then
				vim.notify(
					("Current DAP UI profile: %s"):format(state.profile),
					vim.log.levels.INFO
				)
				return
			end
			apply_profile(profile)
		end, {
			nargs = "?",
			complete = profile_completion,
			desc = "Switch the active DAP UI profile",
		})
	end

	if vim.fn.exists(":DapUiConsoleToggle") == 0 then
		vim.api.nvim_create_user_command("DapUiConsoleToggle", function()
			M.toggle_console()
		end, {
			desc = "Toggle the bottom DAP console layout",
		})
	end

	if vim.fn.exists(":DapUiConsoleGrow") == 0 then
		vim.api.nvim_create_user_command("DapUiConsoleGrow", function()
			M.resize_console(3)
		end, {
			desc = "Increase the bottom DAP console height",
		})
	end

	if vim.fn.exists(":DapUiConsoleShrink") == 0 then
		vim.api.nvim_create_user_command("DapUiConsoleShrink", function()
			M.resize_console(-3)
		end, {
			desc = "Decrease the bottom DAP console height",
		})
	end
end

local function setup_virtual_text()
	require("nvim-dap-virtual-text").setup({
		commented = true,
		highlight_changed_variables = true,
		show_stop_reason = true,
		virt_text_pos = vim.fn.has("nvim-0.10") == 1 and "inline" or "eol",
		display_callback = function(variable, _, _, _, options)
			local value = variable.value:gsub("%s+", " ")
			if options.virt_text_pos == "inline" then
				return " = " .. value
			end
			return variable.name .. " = " .. value
		end,
	})
end

function M.get_profile()
	return state.profile
end

function M.set_profile(profile)
	return apply_profile(profile)
end

function M.toggle_console()
	require("dapui").toggle({ layout = console_layout_index() })
end

function M.resize_console(delta)
	local ok, windows = pcall(require, "dapui.windows")
	if not ok then
		return
	end

	local layout = windows.layouts[console_layout_index()]
	if not layout then
		return
	end

	if not layout:is_open() then
		M.toggle_console()
	end

	if not layout:is_open() then
		return
	end

	layout:update_sizes()
	local current = layout.area_state.size
	local min_height = 4
	local max_height = math.max(vim.o.lines - 8, min_height)
	layout.area_state.size = math.max(min_height, math.min(max_height, current + delta))
	layout:resize()
end

function M.toggle_ui()
	if state.profile == "mochi" and not deck.is_open() then
		M.open_ui()
	elseif ui_is_open() then
		M.close_ui()
	else
		M.open_ui()
	end
end

function M.setup(opts)
	local dap = require("dap")
	console_height = opts.console.height
	deck.setup(opts.panels, opts.code_window)
	setup_signs()
	apply_profile(opts.profile)
	ensure_dapui_command()
	if opts.auto_open then
		dap.listeners.after.event_initialized.mochidap = M.open_ui
	end
	if opts.auto_close then
		for _, event in ipairs({ "event_terminated", "event_exited", "disconnect" }) do
			dap.listeners.before[event].mochidap = M.close_ui
		end
	end
	if opts.virtual_text then
		setup_virtual_text()
	end
end

return M
