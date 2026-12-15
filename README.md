# mochidap.nvim

Keep your code and the current debug panel side by side. Press `Tab` to cycle through scopes, stacks,
watches and breakpoints. The console spans the bottom of the editor.

## Requirements

- Neovim 0.12 or later
- [nvim-dap](https://github.com/mfussenegger/nvim-dap)
- [nvim-dap-ui](https://github.com/rcarriga/nvim-dap-ui) and [nvim-nio](https://github.com/nvim-neotest/nvim-nio)

You can keep your existing adapters. The Python and C/C++ presets are optional.

## Installation

Add this to your [lazy.nvim](https://github.com/folke/lazy.nvim) plugin list. MochiDap calls
`dapui.setup()` when applying a profile, so let it own the layout.

```lua
return {
    "pyxyzc/mochidap.nvim",
    dependencies = {
        "mfussenegger/nvim-dap",
        { "rcarriga/nvim-dap-ui", dependencies = { "nvim-neotest/nvim-nio" } },
    },
    opts = {},
    keys = {
        { "<leader>du", function() require("mochidap").toggle_ui() end, desc = "Toggle debug UI" },
        { "<leader>dc", function() require("dap").continue() end, desc = "Start or continue" },
        { "<leader>db", function() require("dap").toggle_breakpoint() end, desc = "Toggle breakpoint" },
    },
}
```

If you start sessions through other bindings, use `lazy = false` to register the listeners at startup.
For local development, replace `"pyxyzc/mochidap.nvim"` with `dir = "~/Code/mochidap.nvim"`.
With other managers, load the dependencies first and call `require("mochidap").setup()`.

## Try the layouts

Open a source file and press `<leader>du` with the mappings above. You can try both layouts without a running
debug session. Run `:checkhealth mochidap` after loading the plugin to check dependencies.

| Action | Command or key |
| --- | --- |
| Cycle panels in the left window | `Tab` / `Shift-Tab` |
| Show the active profile | `:DapUiProfile` |
| Show all four panels and split the bottom row between REPL and console | `:DapUiProfile vscode` |
| Return to one panel and a full-width console | `:DapUiProfile mochi` |
| Hide or show the bottom row | `:DapUiConsoleToggle` |
| Change its height by three lines | `:DapUiConsoleGrow` / `:DapUiConsoleShrink` |
| Inspect registered configurations by filetype | `:DapCatalog` |

## Configuration

These are the defaults. Use `opts` with lazy.nvim. Call setup once and use `set_profile()` to switch layouts later.

```lua
require("mochidap").setup({
    profile = "mochi",
    panels = { "scopes", "stacks", "watches", "breakpoints" },
    console = { height = 12 },
    auto_open = true,
    auto_close = true,
    virtual_text = false,
    cleanup = false,
    python = false,
    cpp = false,
})
```

- `panels` selects the order and subset used by the Mochi profile. Keep at least one panel.
- `console.height` is the initial height in lines, with a minimum of four.
- `auto_open` opens the layout when a session initializes. `auto_close` closes it on exit, termination or disconnect.
- `code_window` can be a function returning a preferred editing window ID in the current tab.
- `catalog` can be a function receiving a table with `entries`, `headers`, `rows`, `detail_lines(entry)`, `title`
  and `preview_title`. By default the picker uses `vim.ui.select`.
- `virtual_text = true` enables inline values. Add [nvim-dap-virtual-text](https://github.com/theHamsta/nvim-dap-virtual-text)
  to your dependencies.
- `cleanup = true` adds exit cleanup and two commands. `:DapWqa` writes all buffers, disconnects attached services,
  stops launched programs and quits Neovim. `:DapSmartQuit` does the same during debugging and uses `:confirm q`
  when there is no active session.

## Optional adapters

MochiDap does not download adapters. Enable the presets you need in your existing plugin spec.

```lua
opts = { python = true, cpp = true },
```

### Python

Add [nvim-dap-python](https://github.com/mfussenegger/nvim-dap-python) to `dependencies`. Install `debugpy` with
Mason or in your Python environment. The preset looks for Mason's debugpy environment first, then a system
`debugpy-adapter` on Unix or the platform's Python executable.

Open a Python file, set a breakpoint on an executable line with `<leader>db`, press `<leader>dc` and choose
`file`. To connect to a running debugpy service use `require("mochidap.python").attach_service()` for
`127.0.0.1:5678` or `attach_service_prompt()` for a custom address. This module also exports `test_method()`,
`test_class()` and `debug_selection()`.

### C and C++

Install `codelldb` with Mason or place the executable on PATH. Build your program with debug symbols.
Press `<leader>dc` in a C or C++ file to launch a binary, launch with arguments, or attach to a process.
The executable prompt checks common build directories. Quote arguments that contain spaces.

## Lua API

All functions below are available on `require("mochidap")`.

| Purpose | Functions |
| --- | --- |
| Layout | `open_ui()`, `close_ui()`, `toggle_ui()`, `get_profile()`, `set_profile(name)` |
| Panel and console | `next_panel()`, `prev_panel()`, `toggle_console()`, `resize_console(delta)` |
| Inspection | `catalog_entries()`, `open_catalog()`, `get_config()` |
| Session cleanup | `shutdown()`, `smart_quit()`, `write_quit_all()` |

## Tests

Run from the repository root. The smoke suite uses the three required plugins in `stdpath("data")/lazy/`.
The full suite also needs plenary.nvim and nvim-dap-python. Neither suite starts an external debugger.

```sh
nvim --headless -u tests/minimal_init.lua -l tests/run.lua
nvim --headless -u tests/minimal_init.lua -l tests/run.lua --plenary
```

## License

[GPL-3.0-only](LICENSE)
