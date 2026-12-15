-- SPDX-License-Identifier: GPL-3.0-only

vim.opt.runtimepath:prepend(
	vim.fs.joinpath(vim.fn.stdpath("data"), "lazy", "nvim-dap-python")
)
local dap = require("dap")
local python = require("mochidap.python")

describe("Python preset", function()
	local input, run, notify

	before_each(function()
		input, run, notify = vim.fn.input, dap.run, vim.notify
	end)

	after_each(function()
		vim.fn.input, dap.run, vim.notify = input, run, notify
	end)

	it("registers debugpy and service configurations only once", function()
		dap.configurations.python = { { name = "my app", type = "python" } }
		require("mochidap").setup({ python = true })
		assert.equals("function", type(dap.adapters.python))
		local configs = dap.configurations.python
		local count = #configs
		python.setup(dap)
		assert.equals(count, #configs)
		assert.equals("my app", configs[1].name)
		assert.equals("attach", configs[count - 1].request)
		assert.same({ host = "127.0.0.1", port = 5678 }, configs[count - 1].connect)
		assert.equals("function", type(configs[count].connect))
	end)

	it("connects to the requested host and port", function()
		local args
		dap.run = function(opts)
			args = opts
		end
		vim.fn.input = function(_, default)
			return default == "5678" and "8123" or "localhost"
		end
		python.attach_service_prompt()
		assert.same({ host = "localhost", port = 8123 }, args.connect)
		assert.equals("attach", args.request)
	end)

	it("refuses invalid ports before starting an adapter", function()
		vim.notify = function() end
		dap.run = function()
			error("unexpected session")
		end
		vim.fn.input = function()
			return "65536"
		end
		python.attach_service_prompt()
	end)
end)
