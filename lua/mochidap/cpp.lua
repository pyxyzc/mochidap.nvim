-- SPDX-License-Identifier: GPL-3.0-only

local windows = vim.fn.has("win32") == 1

local M = {}

function M.executable()
	local executable = vim.fn.exepath("codelldb")
	if executable ~= "" then
		return executable
	end

	local codelldb_root = vim.fs.joinpath(
		vim.fn.stdpath("data"),
		"mason",
		"packages",
		"codelldb",
		"extension",
		"adapter"
	)

	local path =
		vim.fs.joinpath(codelldb_root, windows and "codelldb.exe" or "codelldb")
	return vim.fn.filereadable(path) == 1 and path or "codelldb"
end

local function default_program()
	local cwd = vim.fn.getcwd()
	local patterns = windows and { "*.exe" } or {}
	for _, dir in ipairs({
		"build",
		"bin",
		"out",
		"Debug",
		"Release",
		"cmake-build-debug",
		"cmake-build-release",
	}) do
		patterns[#patterns + 1] = dir .. (windows and "/**/*.exe" or "/**/*")
	end
	for _, pattern in ipairs(patterns) do
		for _, path in ipairs(vim.fn.globpath(cwd, pattern, false, true)) do
			if vim.fn.filereadable(path) == 1 and vim.fn.executable(path) == 1 then
				return path
			end
		end
	end
	return cwd .. "/"
end

local function prompt_program()
	local path = vim.fn.input("Path to executable: ", default_program(), "file")
	return path ~= "" and path or require("dap").ABORT
end

local function prompt_args()
	return require("dap.utils").splitstr(vim.fn.input("Arguments: "))
end

function M.setup(dap)
	local adapter = {
		type = "server",
		port = "${port}",
		executable = {
			command = M.executable(),
			args = { "--port", "${port}" },
		},
	}

	if windows then
		adapter.executable.detached = false
	end

	dap.adapters.codelldb = dap.adapters.codelldb or adapter

	local configs = {
		{
			name = "C/C++: Launch",
			type = "codelldb",
			request = "launch",
			program = prompt_program,
			cwd = "${workspaceFolder}",
			stopOnEntry = false,
			args = {},
			console = "integratedTerminal",
		},
		{
			name = "C/C++: Launch (args)",
			type = "codelldb",
			request = "launch",
			program = prompt_program,
			cwd = "${workspaceFolder}",
			stopOnEntry = false,
			args = prompt_args,
			console = "integratedTerminal",
		},
		{
			name = "C/C++: Attach to process",
			type = "codelldb",
			request = "attach",
			pid = require("dap.utils").pick_process,
			program = prompt_program,
			cwd = "${workspaceFolder}",
		},
	}

	for _, ft in ipairs({ "c", "cpp" }) do
		local existing = dap.configurations[ft] or {}
		local names = {}
		for _, entry in ipairs(existing) do
			if entry.name then
				names[entry.name] = true
			end
		end
		for _, entry in ipairs(configs) do
			if not names[entry.name] then
				table.insert(existing, vim.deepcopy(entry))
			end
		end
		dap.configurations[ft] = existing
	end
end

return M
