-- SPDX-License-Identifier: GPL-3.0-only

local M = {}

local DEFAULT_ATTACH_HOST = "127.0.0.1"
local DEFAULT_ATTACH_PORT = 5678

function M.executable()
	local debugpy_root =
		vim.fs.joinpath(vim.fn.stdpath("data"), "mason", "packages", "debugpy", "venv")
	for _, python in ipairs({
		vim.fs.joinpath(debugpy_root, "Scripts", "python.exe"),
		vim.fs.joinpath(debugpy_root, "bin", "python"),
	}) do
		if vim.fn.filereadable(python) == 1 then
			return python
		end
	end

	local adapter = vim.fn.exepath("debugpy-adapter")
	if adapter ~= "" and vim.fn.has("win32") == 0 then
		return adapter
	end

	return vim.fn.has("win32") == 1 and "python" or "python3"
end

local function prompt_attach_host()
	local host = vim.fn.input("Python attach host: ", DEFAULT_ATTACH_HOST)
	if host == nil or vim.trim(host) == "" then
		return DEFAULT_ATTACH_HOST
	end
	return vim.trim(host)
end

local function prompt_attach_port(default_port)
	local raw = vim.fn.input("Python attach port: ", tostring(default_port))
	local port = tonumber(raw)
	if not port or port < 1 or port > 65535 or port % 1 ~= 0 then
		vim.notify("Invalid Python attach port: " .. raw, vim.log.levels.ERROR)
		return nil
	end
	return port
end

local function service_attach_config(opts)
	opts = vim.tbl_extend("force", {
		name = string.format(
			"Python: Attach service (%s:%d)",
			DEFAULT_ATTACH_HOST,
			DEFAULT_ATTACH_PORT
		),
		host = DEFAULT_ATTACH_HOST,
		port = DEFAULT_ATTACH_PORT,
	}, opts or {})

	return {
		type = "python",
		request = "attach",
		name = opts.name,
		connect = {
			host = opts.host,
			port = opts.port,
		},
		justMyCode = true,
		subProcess = true,
	}
end

local function ensure_service_configs(dap)
	local configs = dap.configurations.python or {}
	dap.configurations.python = configs

	local names = {}
	for _, config in ipairs(configs) do
		if config.name then
			names[config.name] = true
		end
	end

	local attach_configs = {
		service_attach_config(),
		{
			type = "python",
			request = "attach",
			name = "Python: Attach service (custom host:port)",
			connect = function()
				local host = prompt_attach_host()
				local port = prompt_attach_port(DEFAULT_ATTACH_PORT)
				if not port then
					return require("dap").ABORT
				end
				return {
					host = host,
					port = port,
				}
			end,
			justMyCode = true,
			subProcess = true,
		},
	}

	for _, config in ipairs(attach_configs) do
		if not names[config.name] then
			table.insert(configs, config)
		end
	end
end

local function python_only(method)
	if vim.bo.filetype ~= "python" then
		vim.notify(
			"This debug action only works in Python buffers.",
			vim.log.levels.WARN
		)
		return
	end

	require("dap-python")[method]()
end

function M.attach_service()
	require("dap").run(service_attach_config())
end

function M.attach_service_prompt()
	local host = prompt_attach_host()
	local port = prompt_attach_port(DEFAULT_ATTACH_PORT)
	if not port then
		return
	end

	require("dap").run(service_attach_config({
		name = string.format("Python: Attach service (%s:%d)", host, port),
		host = host,
		port = port,
	}))
end

function M.test_method()
	python_only("test_method")
end

function M.test_class()
	python_only("test_class")
end

function M.debug_selection()
	python_only("debug_selection")
end

function M.setup(dap)
	if not dap.adapters.python then
		require("dap-python").setup(M.executable())
	end
	ensure_service_configs(dap)
end

return M
