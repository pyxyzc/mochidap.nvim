-- SPDX-License-Identifier: GPL-3.0-only

local mochi = require("mochidap")

describe("debug session cleanup", function()
	it("registers cleanup once when requested", function()
		assert.equals(0, vim.fn.exists(":DapSmartQuit"))
		mochi.setup({ cleanup = true })
		mochi.setup({ cleanup = true })
		assert.equals(2, vim.fn.exists(":DapSmartQuit"))
		assert.equals(2, vim.fn.exists(":DapWqa"))
		assert.equals(1, #vim.api.nvim_get_autocmds({ group = "MochiDapExitCleanup" }))
	end)

	it("detaches from a service and terminates only the launched program", function()
		local original = package.loaded.dap
		local called, sessions = {}, {}
		local options = { disconnect_timeout_sec = 3 }
		sessions[1] = {
			config = { request = "attach" },
			adapter = { options = options },
			disconnect = function(_, args)
				called.detach = args
				sessions[1] = nil
			end,
		}
		sessions[2] = { config = { request = "launch" }, adapter = {} }
		local attached, launched = sessions[1], sessions[2]
		package.loaded.dap = {
			sessions = function()
				return sessions
			end,
			set_session = function(s)
				called.selected = s
			end,
			terminate = function()
				called.terminate = true
				sessions[2] = nil
			end,
		}
		local notify = vim.notify
		local ok, err = pcall(mochi.shutdown, { wait = 20 })
		package.loaded.dap = original
		assert.is_true(ok, tostring(err))
		assert.same({ terminateDebuggee = false }, called.detach)
		assert.equals(launched, called.selected)
		assert.is_true(called.terminate)
		assert.equals(options, attached.adapter.options)
		assert.is_nil(launched.adapter.options)
		assert.equals(notify, vim.notify)
	end)
end)
