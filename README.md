# conflict.nvim

A vibecoded Neovim plugin to visualize and resolve git conflicts, written in Lua.
There are plenty other plugins that do pretty much the same thing, but none did exactly what I wanted so I used ClaudeCode to write another one as I wanted.

- https://github.com/rhysd/conflict-marker.vim
- https://github.com/inkarkat/vim-ConflictMotions
- https://github.com/akinsho/git-conflict.nvim
- https://github.com/whiteinge/diffconflicts
- https://github.com/christoomey/vim-conflicted
- https://github.com/spacedentist/resolve.nvim/
- https://github.com/samoshkin/vim-mergetool
- https://github.com/tronikelis/conflict-marker.nvim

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
  "Valentin-Guillet/conflict.nvim",
  opts = {},   -- or pass a config table; see Configuration below
}
```

Using [packer.nvim](https://github.com/wbthomason/packer.nvim):

```lua
use {
  "Valentin-Guillet/conflict.nvim",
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
  -- Show "Conflict N of M" after each navigation keymap.
  -- Defaults to true when 'S' is absent from 'shortmess' (same convention as gitsigns).
  navigation_message = true,  -- or false to silence
  mappings = {
    next_start  = "]x",   -- [count] next conflict start   (<<<<<<< HEAD)
    prev_start  = "[x",   -- [count] previous conflict start
    next_end    = "]X",   -- [count] next conflict end     (>>>>>>> branch)
    prev_end    = "[X",   -- [count] previous conflict end
    next_marker = "]=",   -- [count] next conflict marker  (any marker)
    prev_marker = "[=",   -- [count] previous conflict marker
  },
  textobjects = {
    a_conflict = "ax",    -- [count] full conflict blocks (markers included)
    a_section  = "a=",    -- [count] sections with leading marker (+ trailing for theirs)
    i_section  = "i=",    -- [count] inner sections without markers
  },
  resolve = {
    ours   = { "<leader>gco", "<leader>gc<" },
    base   = { "<leader>gcb", "<leader>gc|" },
    theirs = { "<leader>gct", "<leader>gc>" },
    both   = { "<leader>gca", "<leader>gc+" },
    cursor = "<leader>gc.",
    ours_all   = "<leader>gcO",
    base_all   = "<leader>gcB",
    theirs_all = "<leader>gcT",
  },
})
```

## Mappings

### Navigation

| Mode | Default | Description |
|------|---------|-------------|
| `n`  | `]x`    | Go to `[count]` next start of a conflict (`<<<<<<<`) |
| `n`  | `[x`    | Go to `[count]` previous start of a conflict |
| `n`  | `]X`    | Go to `[count]` next end of a conflict (`>>>>>>>`) |
| `n`  | `[X`    | Go to `[count]` previous end of a conflict |
| `n`  | `]=`    | Go to `[count]` next conflict marker (any of the four) |
| `n`  | `[=`    | Go to `[count]` previous conflict marker |
| `n`  | `%`     | Cycle to next conflict marker (via matchit / vim-matchup) |
| `n`  | `<leader>gcq` | Populate quickfix list with all conflicts in the repository |

### Text objects

| Mode   | Default | Description |
|--------|---------|-------------|
| `o`/`x`| `ax`    | `[count]` full conflict blocks, all markers included |
| `o`/`x`| `ix`    | `[count]` inner conflict blocks: between `<<<<<<<` and `>>>>>>>` (exclusive) |
| `o`/`x`| `a=`    | `[count]` conflict sections with their leading marker¹ |
| `o`/`x`| `i=`    | `[count]` inner conflict sections, no markers |

### Two-way diff

Opens a new tab with two diff-enabled scratch buffers so you can use `:diffget` / `:diffput` to resolve conflicts visually.

| Mode | Default | Description |
|------|---------|-------------|
| `n`  | `<leader>gcs` | Single conflict: left = **ours**, right = **theirs** |
| `n`  | `<leader>gcS` | Whole file: left = **ours**, right = **theirs** |
| `n`  | `<leader>gcr` | Single conflict: left = **theirs**, right = **ours** |
| `n`  | `<leader>gcR` | Whole file: left = **theirs**, right = **ours** |

**Inside the diff tab:**

- `:w` on the **left** buffer writes the resolved content back to the original file and reloads it.
- The **right** buffer is a free-form draft; it is never written automatically.
- `<leader>b` toggles a read-only **base** reference split to the right (diff3 only; notifies when no base is available). Press again to close it. Press `q` inside the base split to close it.
- Closing the tab (`:tabclose`, etc.) discards any unsaved changes; the original file is unchanged unless `:w` was called.
- When the diff tab is the last remaining tabpage, Neovim quits automatically (`close_if_last = true`; set to `false` to disable).

For single-conflict mode, only the current conflict differs between the two buffers — all other conflicts are identical in both, so the diff stays focused.



All resolve mappings work from anywhere inside a conflict block.
Each replaces the **entire** conflict (all four marker lines + content) with the chosen section(s), leaving no markers behind.

| Mode | Default | Description |
|------|---------|-------------|
| `n`  | `<leader>gco` / `<leader>gc<` | Keep **ours** (`<<<<<<<` side) |
| `n`  | `<leader>gcb` / `<leader>gc\|` | Keep **base** (diff3 `\|\|\|\|\|\|\|` side) |
| `n`  | `<leader>gct` / `<leader>gc>` | Keep **theirs** (`>>>>>>>` side) |
| `n`  | `<leader>gca` / `<leader>gc+` | Keep **both** (ours then theirs, no markers) |
| `n`  | `<leader>gc.` / `<leader>gcc` | Keep the **section under the cursor** |
| `n`  | `<leader>gcO` | Keep **ours** for **all** conflicts in the file |
| `n`  | `<leader>gcB` | Keep **base** for **all** conflicts (conflicts without a base are left as is) |
| `n`  | `<leader>gcT` | Keep **theirs** for **all** conflicts in the file |

Each `resolve` key accepts a string or a list of strings, so you can assign as many or as few keys as you like.


**Sections** inside a conflict block:

```
<<<<<<< HEAD          ← start marker  (ax / ]= [=)             excluded by ix
...ours content...
||||||| base          ← base marker   (ax / ix / a= base / ]= [=)
...base content...
=======               ← sep marker    (ax / ix / a= theirs / ]= [=)
...theirs content...
>>>>>>> branch-name   ← stop marker   (ax / a= theirs / ]X [X)  excluded by ix
```

`a=` selection ranges by section:

| Section | `a=` selects                   | `i=` selects         |
|---------|--------------------------------|----------------------|
| ours    | `<<<<<<<` … line before next marker | ours content only |
| base    | `|||||||` … line before `=======`   | base content only |
| theirs  | `=======` … `>>>>>>>`               | theirs content only |

## How it works

An autocommand on `BufRead` and `BufWritePost` checks whether the buffer
contains a `<<<<<<<` marker.  If it does, the buffer-local keymaps are
installed and `b:match_words` is set so that **matchit** / **vim-matchup** can
cycle through conflict markers with `%`; if not (e.g. after resolving the last
conflict and saving), they are removed.
