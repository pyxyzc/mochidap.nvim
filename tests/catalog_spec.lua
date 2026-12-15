-- SPDX-License-Identifier: GPL-3.0-only

local dap = require("dap")
local mochi = require("mochidap")

describe("DAP catalog", function()
	it("reads live user configurations without starting an adapter", function()
		local view
		mochi.setup({
			catalog = function(opts)
				view = opts
			end,
		})
		dap.adapters.example = function()
			error("should not run")
		end
		dap.configurations.rust = {
			{ name = "Launch binary", type = "example", request = "launch" },
		}
		vim.cmd.DapCatalog()
		assert.equals("rust", view.entries[1].id)
		assert.equals("example", view.rows[1][3])
		assert.matches(
			"Launch binary",
			table.concat(view.detail_lines(view.entries[1]), "\n")
		)
		dap.configurations.c =
			{ { type = "other", request = "attach", name = "Remote" } }
		mochi.open_catalog()
		assert.equals(2, #view.entries)
		assert.equals("C", view.entries[1].label)
	end)
end)
