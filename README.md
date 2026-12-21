# create-path.nvim

Neovim plugin to create the file or directory at the path under the cursor.

It supports:

- paths in backticks, like `` `path/to/a/file` ``
- absolute paths, like `/absolute/path/to/a/folder/`
- plain path tokens under the cursor

A trailing `/` means "directory". Missing parent directories are created.

## Install

### lazy.nvim

```lua
{
  "hpcsc/create-path.nvim",
  opts = {
    open = false, -- open the created path
    base = "ask", -- "ask", "file", "root", or "cwd" for relative paths
    select = "snacks", -- "snacks" or "vim_ui" for ask mode
    notify = true,
  },
  keys = {
    { "<leader>cf", function() require("create_path").create() end, desc = "Create path under cursor" },
    { "<leader>cF", function() require("create_path").create({ open = true }) end, desc = "Create path under cursor and open" },
  },
}
```

## Usage

- `:CreatePath` - create the path under cursor (does not open by default)
- `:CreatePath open` - create and open
- `:CreatePath no-open` - create without opening

Lua API:

```lua
require("create_path").create()
require("create_path").create({ open = true })
require("create_path").create({ base = "file" })
require("create_path").create({ base = "root" })
require("create_path").create({ base = "cwd" })
```

## Options

- `open` (boolean, default `false`): open the file or directory after creating it.
- `base` (`"ask"`, `"file"`, `"root"`, or `"cwd"`, default `"ask"`): how to resolve relative paths.
  - `"ask"` prompts to choose current file directory, repository root, or current working directory.
  - `"file"` uses the current buffer's directory.
  - `"root"` uses the Git repository root (falls back to current working directory).
  - `"cwd"` uses the current working directory.
- `select` (`"snacks"` or `"vim_ui"`, default `"snacks"`): UI used when `base = "ask"`.
  - `"snacks"` uses `Snacks.picker.select` directly when available, then falls back to `vim.ui.select`. This bypasses any global `vim.ui.select` provider.
  - `"vim_ui"` uses the current `vim.ui.select` provider. Snacks can provide this with `picker = { ui_select = true }`; Telescope can provide it with `telescope-ui-select.nvim`. Enable only one global provider; the last one loaded wins.
- `notify` (boolean, default `true`): show status messages.

Absolute paths ignore `base`.
In ask mode, each choice shows the resolved directory path.
