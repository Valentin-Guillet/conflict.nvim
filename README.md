# conflict.nvim

A Neovim plugin to visualize and resolve git conflicts, written in Lua.

## Features

- Buffer-local mappings that activate only in files containing conflict markers.
- Mappings are automatically removed once all conflicts are resolved (on the next write).
- Supports `[count]` prefixes on every motion.
- Wraps around the buffer (like `/` with `'wrapscan'`).
- Recognises all four conflict marker types, including the diff3 base section
  (`|||||||`) produced by `merge.conflictstyle=diff3`.

## Installation

Using [lazy.nvim](https://github.com/folke/lazy.nvim):

```lua
{
  "username/conflict.nvim",
  opts = {},   -- or pass a config table; see Configuration below
}
```

Using [packer.nvim](https://github.com/wbthomason/packer.nvim):

```lua
use {
  "username/conflict.nvim",
  config = function()
    require("conflict").setup()
  end,
}
```

## Configuration

Call `setup()` once, anywhere in your Neovim config.  All keys are optional and
fall back to the defaults shown below.

```lua
require("conflict").setup({
  mappings = {
    next_start  = "]x",   -- [count] next conflict start   (<<<<<<< HEAD)
    prev_start  = "[x",   -- [count] previous conflict start
    next_end    = "]X",   -- [count] next conflict end     (>>>>>>> branch)
    prev_end    = "[X",   -- [count] previous conflict end
    next_marker = "]=",   -- [count] next conflict marker  (any marker)
    prev_marker = "[=",   -- [count] previous conflict marker
  },
})
```

## Mappings

| Mode | Default | Description |
|------|---------|-------------|
| `n`  | `]x`    | Go to `[count]` next start of a conflict (`<<<<<<<`) |
| `n`  | `[x`    | Go to `[count]` previous start of a conflict |
| `n`  | `]X`    | Go to `[count]` next end of a conflict (`>>>>>>>`) |
| `n`  | `[X`    | Go to `[count]` previous end of a conflict |
| `n`  | `]=`    | Go to `[count]` next conflict marker (any of the four) |
| `n`  | `[=`    | Go to `[count]` previous conflict marker |

Conflict markers recognised:

```
<<<<<<< HEAD          ← start  (]x / [x)
...ours...
||||||| base          ← base   (]= / [= only)
...base...
=======               ← sep    (]= / [= only)
...theirs...
>>>>>>> branch-name   ← end    (]X / [X)
```

## How it works

An autocommand on `BufRead` and `BufWritePost` checks whether the buffer
contains a `<<<<<<<` marker.  If it does, the six buffer-local keymaps are
installed; if not (e.g. after resolving the last conflict and saving), they are
removed.
