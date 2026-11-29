# rex-ai.nvim

A lightweight Neovim plugin for managing a persistent AI CLI side panel (`agy`, `claude`, or any CLI) inside the [Rex](https://rex.superlogical.com) terminal multiplexer.

## Features

- **Configurable panel placement & size**: Open on `"left"`, `"right"`, `"top"`, or `"bottom"` at any percentage (`1`–`99` or fraction `0.0`–`1.0`), with per-command overrides (`side=`, `width=`, `focus=`, `tool=`).
- **Non-destructive toggle**: Detaches the Rex block without killing your running AI session and re-attaches it cleanly.
- **Exact context sending**:
  - Send current file (`@path`) from normal buffers or file explorers (`oil`, `neo-tree`, `nvim-tree`, `mini.files`, `snacks`).
  - Send exact visual selections (`v` / `V` / `<C-v>`) using terminal bracketed paste (safe for multi-line snippets and text starting with `-`).
  - Send cursor line (`@path:line`) or linewise range (`@path:start-end`).
- **Multi-tool switching**: Switch between AI CLIs on the fly via `vim.ui.select`.
- **Idiomatic `:RexAI` commands**: Designed to work seamlessly with `lazy.nvim` `keys = { ... }` lazy-loading (just like `trouble.nvim`).

## Requirements

- Neovim >= 0.10
- [Rex](https://rex.superlogical.com) terminal (`rex` CLI available via `REX_BIN_DIR` or `$PATH`)
- Tip: Turn off **Autobalance Splits** in Rex Settings (`Settings → Interface → Splits & Focus → Autobalance Splits`) so Rex preserves your configured panel width.

## Installation (`lazy.nvim`)

```lua
return {
	dir = "~/src/github/nvim-plugin/rex-ai.nvim",
	cmd = "RexAI",
	opts = {
		width = 30, -- 30% (also accepts 0.3)
		side = "right", -- "left" | "right" | "top" | "bottom"
		active = "agy",
	},
	keys = {
		{ "<leader>ac", "<cmd>RexAI toggle<cr>", desc = "Toggle AI panel" },
		{ "<leader>ax", "<cmd>RexAI focus<cr>", mode = { "n", "t", "i", "x" }, desc = "Focus AI panel" },
		{ "<leader>aS", "<cmd>RexAI select<cr>", desc = "Select AI CLI" },
		{ "<leader>ad", "<cmd>RexAI close<cr>", desc = "Close AI panel" },
		{ "<leader>ar", "<cmd>RexAI resume<cr>", desc = "Resume AI session" },
		{ "<leader>aC", "<cmd>RexAI continue<cr>", desc = "Continue AI session" },
		{ "<leader>ab", "<cmd>RexAI send file<cr>", desc = "Send current file" },
		{ "<leader>as", "<cmd>RexAI send selection<cr>", mode = "v", desc = "Send selection" },
		{
			"<leader>as",
			"<cmd>RexAI send file<cr>",
			ft = { "NvimTree", "neo-tree", "oil", "minifiles", "netrw", "snacks_picker_list" },
			desc = "Send file from explorer",
		},
		{ "<leader>at", "<cmd>RexAI send this<cr>", mode = { "x", "n" }, desc = "Send this" },
	},
}
```

You can also pass per-command overrides directly in `<cmd>`:

```lua
keys = {
	{ "<leader>ac", "<cmd>RexAI toggle<cr>", desc = "Toggle AI panel" },
	{ "<leader>aB", "<cmd>RexAI toggle side=bottom width=40<cr>", desc = "Toggle AI panel (bottom)" },
	{ "<leader>aO", "<cmd>RexAI open focus=false<cr>", desc = "Open AI panel without focus" },
}
```

## Configuration

All options with their defaults:

```lua
require("rex-ai").setup({
	-- Panel size as percentage (1-99) or fraction (0-1).
	-- Controls width for "left"/"right" and height for "top"/"bottom".
	width = 30,

	-- Panel position relative to Neovim: "left" | "right" | "top" | "bottom"
	side = "right",

	-- Label used to identify and rediscover the Rex block across restarts
	label = "ai-panel",

	-- Default active tool key from `tools`
	active = "agy",

	-- Delay (ms) before pasting when spawning a brand-new panel via `send()`
	startup_delay = 600,

	-- Shell used to run CLI commands (nil uses $SHELL or "zsh")
	shell = nil,

	-- AI CLI tool definitions
	tools = {
		agy = {
			cmd = "~/.local/bin/agy",
			cont = "~/.local/bin/agy -c",
			resume = "~/.local/bin/agy --resume",
		},
		claude = {
			cmd = "claude",
			cont = "claude -c",
			resume = "claude -r",
		},
	},

	-- Optional keymap specs if you prefer defining keys inside `setup()`
	-- instead of lazy.nvim's top-level `keys`. Supports `mode`, `desc`, `icon` (which-key), and `ft`.
	keys = {},
})
```

## Commands

| Command | Description |
| --- | --- |
| `:RexAI` / `:RexAI toggle [opts]` | Toggle panel visibility (detach / re-attach) |
| `:RexAI open [opts]` | Open or focus the panel |
| `:RexAI close` | Kill the AI panel block |
| `:RexAI focus [opts]` | Focus the AI panel |
| `:RexAI select [opts]` | Pick active AI CLI tool |
| `:RexAI resume [opts]` | Restart panel with active tool's `resume` command |
| `:RexAI continue [opts]` | Restart panel with active tool's `cont` command |
| `:RexAI send [file\|selection\|this] [opts]` | Send context to the AI panel |

Supported inline `[opts]`: `side=left|right|top|bottom`, `width=<1-99>`, `focus=true|false`, `tool=<name>`.

## Lua API

```lua
local rex_ai = require("rex-ai")

rex_ai.open(opts)
rex_ai.toggle(opts)
rex_ai.focus(opts)
rex_ai.close()
rex_ai.select(opts)
rex_ai.resume(opts)
rex_ai.continue(opts)
rex_ai.send("file" | "selection" | "this", opts)
rex_ai.is_rex()
```

## License

MIT
