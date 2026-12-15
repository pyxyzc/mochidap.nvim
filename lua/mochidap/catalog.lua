-- SPDX-License-Identifier: GPL-3.0-only

local M = {}

local labels = { python = "Python", c = "C", cpp = "C++" }
local order = { python = 1, c = 2, cpp = 3 }
local render_catalog

local function sorted_keys(tbl)
	local keys = vim.tbl_keys(tbl)
	table.sort(keys)
	return keys
end

local function compare_config_entries(left, right)
	if left.type ~= right.type then
		return left.type < right.type
	end
	if left.request ~= right.request then
		return left.request < right.request
	end
	return left.name < right.name
end

local function normalize_adapter(adapter)
	if type(adapter) == "function" then
		return "function adapter"
	end

	if type(adapter) ~= "table" then
		return "<unknown>"
	end

	local parts = {}
	if adapter.type then
		parts[#parts + 1] = adapter.type
	end
	if type(adapter.command) == "string" and adapter.command ~= "" then
		parts[#parts + 1] = adapter.command
	end
	if
		type(adapter.executable) == "table"
		and type(adapter.executable.command) == "string"
	then
		parts[#parts + 1] = adapter.executable.command
	end
	if adapter.port then
		parts[#parts + 1] = ("port=%s"):format(adapter.port)
	end

	if vim.tbl_isempty(parts) then
		return "<configured>"
	end

	return table.concat(parts, " | ")
end

local function configuration_index()
	local dap = require("dap")
	local by_filetype = {}

	for filetype, configs in pairs(dap.configurations) do
		local config_entries = {}
		local adapters = {}

		for _, config in ipairs(configs or {}) do
			config_entries[#config_entries + 1] = {
				name = tostring(config.name or "<unnamed>"),
				request = tostring(config.request or "<unknown>"),
				type = tostring(config.type or "<unknown>"),
			}

			if type(config.type) == "string" and not adapters[config.type] then
				adapters[config.type] = normalize_adapter(dap.adapters[config.type])
			end
		end

		table.sort(config_entries, compare_config_entries)

		by_filetype[filetype] = {
			adapters = adapters,
			configurations = config_entries,
		}
	end

	return by_filetype
end

function M.entries()
	local index = configuration_index()
	local filetypes = vim.tbl_keys(index)
	table.sort(filetypes, function(a, b)
		local left, right = order[a] or 4, order[b] or 4
		if left == right then
			return a < b
		end
		return left < right
	end)
	local entries = {}
	for _, ft in ipairs(filetypes) do
		local info = index[ft]
		entries[#entries + 1] = {
			id = ft,
			label = labels[ft] or ft,
			filetypes = { ft },
			adapter_names = sorted_keys(info.adapters),
			adapters = info.adapters,
			configurations = info.configurations,
			configured = #info.configurations > 0,
		}
	end
	return entries
end

function M.summary_headers()
	return {
		"Language",
		"Filetypes",
		"DAP Adapters",
		"Status",
	}
end

function M.summary_rows(entries)
	entries = entries or M.entries()

	local rows = {}
	for _, entry in ipairs(entries) do
		rows[#rows + 1] = {
			entry.label,
			table.concat(entry.filetypes, ", "),
			#entry.adapter_names > 0 and table.concat(entry.adapter_names, ", ") or "-",
			entry.configured and "ready" or "missing",
		}
	end

	return rows
end

function M.detail_lines(entry)
	local lines = {
		("Language : %s"):format(entry.label),
		("Filetypes: %s"):format(table.concat(entry.filetypes, ", ")),
		("Status   : %s"):format(entry.configured and "configured" or "not configured"),
	}

	if entry.configured then
		lines[#lines + 1] = ("Adapters : %s"):format(
			table.concat(entry.adapter_names, ", ")
		)
		lines[#lines + 1] = ""

		for _, adapter_name in ipairs(entry.adapter_names) do
			lines[#lines + 1] = ("[adapter %s]"):format(adapter_name)
			lines[#lines + 1] = ("  detail: %s"):format(entry.adapters[adapter_name])
			lines[#lines + 1] = ""
		end

		lines[#lines + 1] = "Configurations:"
		for _, config in ipairs(entry.configurations) do
			lines[#lines + 1] = ("  - [%s] %s"):format(config.request, config.name)
		end
	else
		lines[#lines + 1] = "Adapters : -"
		lines[#lines + 1] = ""
		lines[#lines + 1] = "No DAP configuration is registered for this language yet."
	end

	return lines
end

function M.open()
	local entries = M.entries()
	if #entries == 0 then
		vim.notify(
			"No DAP configurations registered.",
			vim.log.levels.INFO,
			{ title = "MochiDap" }
		)
		return
	end
	if render_catalog then
		return render_catalog({
			title = "DAP Catalog",
			preview_title = "DAP Details",
			entries = entries,
			headers = M.summary_headers(),
			rows = M.summary_rows(entries),
			detail_lines = M.detail_lines,
		})
	end
	vim.ui.select(entries, {
		prompt = "DAP configurations",
		format_item = function(entry)
			return entry.label .. " · " .. table.concat(entry.adapter_names, ", ")
		end,
	}, function(entry)
		if entry then
			vim.lsp.util.open_floating_preview(
				M.detail_lines(entry),
				"text",
				{ border = "rounded" }
			)
		end
	end)
end

function M.setup(renderer)
	render_catalog = renderer
	if vim.fn.exists(":DapCatalog") == 0 then
		vim.api.nvim_create_user_command("DapCatalog", M.open, {
			desc = "Browse registered debug adapters and configurations",
		})
	end
end

return M
