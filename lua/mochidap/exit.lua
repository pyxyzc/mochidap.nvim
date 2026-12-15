-- SPDX-License-Identifier: GPL-3.0-only

local M = {}

local function list_sessions(dap)
	local result = {}
	for _, session in pairs(dap.sessions()) do
		table.insert(result, session)
	end
	return result
end

local function has_active_dap_session()
	local ok_dap, dap = pcall(require, "dap")
	if not ok_dap then
		return false
	end

	return dap.session() ~= nil or next(dap.sessions()) ~= nil
end

local function with_suppressed_exit_messages(fn)
	local original_notify = vim.notify
	local suppressed_messages = {
		"Session terminated",
		"Debug adapter disconnected",
	}

	vim.notify = function(message, level, opts)
		local text = type(message) == "string" and message or tostring(message)
		for _, item in ipairs(suppressed_messages) do
			if text:find(item, 1, true) then
				return
			end
		end
		return original_notify(message, level, opts)
	end

	local ok, err = pcall(fn)
	vim.notify = original_notify
	if not ok then
		error(err)
	end
end

function M.shutdown(opts)
	opts = vim.tbl_extend("force", {
		silent = true,
		wait = 1200,
	}, opts or {})

	local ok_dap, dap = pcall(require, "dap")
	if not ok_dap then
		return
	end

	local visuals = require("mochidap.visuals")
	local ok_repl, repl = pcall(require, "dap.repl")
	local sessions = list_sessions(dap)

	pcall(visuals.close_ui)

	if ok_repl then
		pcall(repl.close)
	end

	if #sessions == 0 and dap.session() == nil then
		return
	end

	local function cleanup()
		for _, session in ipairs(sessions) do
			local previous = session.adapter.options
			session.adapter.options =
				vim.tbl_extend("force", session.adapter.options or {}, {
					disconnect_timeout_sec = 0.1,
				})

			local ok, err = pcall(function()
				if session.config.request == "attach" then
					session:disconnect({ terminateDebuggee = false })
				else
					dap.set_session(session)
					dap.terminate()
				end
			end)
			session.adapter.options = previous
			if not ok then
				vim.notify("MochiDap: " .. tostring(err), vim.log.levels.WARN)
			end
		end

		vim.wait(opts.wait, function()
			return next(dap.sessions()) == nil
		end, 20)

		pcall(visuals.close_ui)

		if ok_repl then
			pcall(repl.close)
		end
	end

	if opts.silent then
		with_suppressed_exit_messages(cleanup)
	else
		cleanup()
	end
end

function M.write_quit_all()
	vim.cmd("wall")
	M.shutdown()
	vim.cmd("qa")
end

function M.smart_quit()
	if has_active_dap_session() then
		M.write_quit_all()
		return
	end

	vim.cmd("confirm q")
end

function M.setup()
	local group = vim.api.nvim_create_augroup("MochiDapExitCleanup", { clear = true })

	vim.api.nvim_create_autocmd("VimLeavePre", {
		group = group,
		callback = function()
			M.shutdown()
		end,
	})

	if vim.fn.exists(":DapWqa") == 0 then
		vim.api.nvim_create_user_command("DapWqa", M.write_quit_all, {
			desc = "Write all, stop DAP quietly, quit all",
		})
	end

	if vim.fn.exists(":DapSmartQuit") == 0 then
		vim.api.nvim_create_user_command("DapSmartQuit", M.smart_quit, {
			desc = "Quit normally, or stop DAP quietly and quit all when debugging",
		})
	end
end

return M
