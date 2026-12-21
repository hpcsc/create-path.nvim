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
  dir = "~/Personal/Code/create-path.nvim", -- or the git URL once published
  opts = {
    open = false, -- open the created path
    base = "file", -- "file" or "cwd" for relative paths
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
require("create_path").create({ base = "cwd" })
```

## Options

- `open` (boolean, default `false`): open the file or directory after creating it.
- `base` (`"file"` or `"cwd"`, default `"file"`): base directory for relative paths. `"file"` uses the current buffer's directory.
- `notify` (boolean, default `true`): show status messages.
