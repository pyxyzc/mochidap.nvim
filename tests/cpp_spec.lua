-- SPDX-License-Identifier: GPL-3.0-only

local dap = require("dap")
local cpp = require("mochidap.cpp")

describe("C and C++ preset", function()
	local input = vim.fn.input
	after_each(function()
		vim.fn.input = input
	end)

	it("configures launch and attach for both languages", function()
		require("mochidap").setup({ cpp = true })
		assert.equals("server", dap.adapters.codelldb.type)
		assert.equals("string", type(dap.adapters.codelldb.executable.command))
		assert.same(dap.configurations.c, dap.configurations.cpp)
		assert.equals(3, #dap.configurations.cpp)
		assert.equals("attach", dap.configurations.cpp[3].request)
		assert.equals("function", type(dap.configurations.cpp[3].pid))
	end)

	it("uses the program prompt and keeps quoted arguments together", function()
		vim.fn.input = function(prompt)
			if prompt == "Arguments: " then
				return [[one "two three"]]
			end
			return "project path/demo"
		end
		local launch = dap.configurations.cpp[2]
		assert.equals("project path/demo", launch.program())
		assert.same({ "one", "two three" }, launch.args())
	end)

	it("keeps existing adapters and configurations", function()
		local custom = function() end
		local target = {
			adapters = { codelldb = custom },
			configurations = { c = { { name = "my app" } } },
		}
		cpp.setup(target)
		cpp.setup(target)
		assert.equals(custom, target.adapters.codelldb)
		assert.equals("my app", target.configurations.c[1].name)
		assert.equals(4, #target.configurations.c)
		assert.equals(3, #target.configurations.cpp)
	end)
end)
