<h1 align="center">Qt Assistant for Neovim</h1>

<p align="center">
  <b>Complete Qt C++ development loop inside Neovim — project management · UI Designer · class generation · build · debug</b>
</p>

<p align="center">
  **English** | [简体中文](README.zh-CN.md)
</p>

<p align="center">
  <a href="https://github.com/2774326573/qt-assistant.nvim/actions/workflows/tests.yml"><img src="https://img.shields.io/github/actions/workflow/status/2774326573/qt-assistant.nvim/tests.yml?branch=main&label=tests&style=flat-square" alt="tests" /></a>
  <img src="https://img.shields.io/badge/Neovim-0.8%2B-green?style=flat-square" alt="Neovim 0.8+" />
  <img src="https://img.shields.io/badge/Lua-100%25-blue?style=flat-square" alt="Lua" />
  <img src="https://img.shields.io/badge/License-MIT-orange?style=flat-square" alt="MIT" />
  <img src="https://img.shields.io/badge/Qt-5.15%20%7C%206.x-41cd52?style=flat-square" alt="Qt" />
</p>

---

## ✨ Features

| Feature | Description | Entry |
| --- | --- | --- |
| 🗂 Project management | Create/open Qt projects with standard structure, multi-module workspaces | `:QtNewProject` |
| 🎨 UI Designer | Create/edit `.ui` files and launch Qt Designer in one key | `:QtDesigner` |
| ⚙️ Class generation | Generate paired C++ classes from `.ui` files via `uic` | `:QtCreateClass` |
| 🔨 Build system | Auto-detects CMake / qmake / xmake, CMake Presets support | `:QtBuild` |
| 🐞 Debugging | nvim-dap integration, auto-locates the executable | `:QtDebug` |
| 🔌 Toolchain manager | Auto-discovers local Qt toolchains; the host picks and it persists | `:QtSelectKit` |
| 📝 Custom templates | Template data lives in plain files + host override API | [docs/TEMPLATES.md](docs/TEMPLATES.md) |

## 📦 Installation

> The repo name is `qt-assistant.nvim` (lazy.nvim recognizes the `.nvim` suffix).

[folke/lazy.nvim](https://github.com/folke/lazy.nvim):

```lua
{
    "2774326573/qt-assistant.nvim",
    cmd = { "QtAssistant", "QtNewProject", "QtDesigner", "QtBuild", "QtRun" }, -- lazy-load
    config = function()
        require('qt-assistant').setup({
            enable_default_keymaps = true,  -- <leader>q* keymaps
            build_system = "auto",          -- CMake -> qmake -> xmake auto-detection
        })
    end
}
```

[wbthomason/packer.nvim](https://github.com/wbthomason/packer.nvim):

```lua
use { '2774326573/qt-assistant.nvim', config = function() require('qt-assistant').setup() end }
```

## 🚀 30-second quick start

```vim
:QtNewProject MyApp widget_app    " create a project
:QtNewUi mainwindow               " new UI file, opens Designer
:QtCreateClass MainWin main_window mainwindow.ui   " generate class from .ui
:QtBuild                          " build
:QtRun                            " run
```

The project wizard offers CMake, xmake, or both. In a project with both build files, `:QtBuild` and `:QtDebug` ask which tool to use. `:QtRun` reuses that project's selection for the current Neovim session. An explicit `build_system` setting takes priority.

Keymaps (Leader + q): `qa` main UI · `qp/qo` project · `qu/qe/qd` UI · `qb/qr` build/run.

## 📚 Documentation

| Document | Content |
| --- | --- |
| [docs/USAGE.md](docs/USAGE.md) | Full command table, keymaps, workflows, debugging, xmake, vcpkg, CMake Presets, troubleshooting |
| [docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) | Layered architecture & module map (app / core / ui / templates) |
| [docs/TOOLCHAIN.md](docs/TOOLCHAIN.md) | Qt toolchain discovery, broadcast, host selection & persistence |
| [docs/TEMPLATES.md](docs/TEMPLATES.md) | Template directory, placeholder syntax, host customization API |
| [docs/NEW_FEATURES.md](docs/NEW_FEATURES.md) | Feature iteration log |

### Quick menu and widget panel

Open `:QtAssistant` and press a shortcut, click an item or use the arrow keys and Enter. In the menu, `A` builds and runs the project and `q` closes the menu.

Run `:QtInsertWidget` (`<leader>Qi`) in a Qt source file or form, or press `a` on a layout in `:QtWidgets`. The panel prefers the current file and shows its target at the top left. Follow the `+` marker on the right. Grid coordinates start at zero.

- Choose a button with `1`, label with `2`, line edit with `3` or any type with `b`. Press `t` to change the text.
- Click a property or select it with `j/k` and press Enter. Use the arrow keys to adjust numbers and `p` to change the parent. Click an empty grid cell to move the draft. Known overlaps are blocked.
- Press `Tab` to browse existing controls with `j/k` and inspect their properties and source locations. Enter selects the enclosing layout. Another `Tab` returns to the draft. Narrow screens show one pane at a time.
- Use `m` to switch between available form and C++ targets and `v` to toggle code preview.
- Press `s` to insert, `a` to insert and add another, or `S` to insert and bind a signal. Changes stay in the buffer and can be undone with `u`. Press `q` or Esc to discard only the current draft.

Opening the panel reads current buffers and related files. It recognizes form XML and common C++ constructors, setters and layout calls. The diagram shows logical positions. Runtime branches, loops and final pixel sizes can differ.

Large forms open with a compact parent tree beneath a local diagram. Press `o` to toggle all controls. Use `Tab` to focus the tree, Space to show or hide a parent's immediate controls, Page Up / Page Down to scroll, and `gg` / `G` to jump to the ends. Press `p` to find a parent directly.

The diagram shows each control's icon and caption, falling back to its name. Select a tree entry to inspect its class, source location and properties on the left. Set `vim.g.qt_assistant_icons = false` to use short text labels without a Nerd Font.

Choosing the main window or its central widget targets the existing central layout when available. An empty main window in a form gets a central widget and layout on first insertion. Toolbars accept widgets. To add a toolbar to the main window, press `b` and choose `QToolBar`.

### Offline docs `:QtDocs` (zero-config)

`setup()` runs an async bootstrap (never blocks startup):

- First run auto-downloads the Qt 6 offline docset (~190MB, official Kapeli feed) and extracts it to `stdpath("data")/qt-docsets/`
- Auto pre-clones [outline.nvim](https://github.com/hedyhli/outline.nvim) (falls back to a gh-proxy mirror), so opening a page shows a heading outline sidebar
- Checks the markdown treesitter parser (auto `:TSInstall markdown` when nvim-treesitter is present)
- Fully idempotent: ready items are skipped; a failed item only warns and never breaks other features

```lua
require('qt-assistant').setup({
    docs = {
        docset_path = nil,      -- default: stdpath("data")/qt-docsets/Qt.docset
        docset_url = "https://kapeli.com/feeds/Qt.tgz",
        auto_bootstrap = true,  -- set false for fully manual
        keep_archive = false,   -- delete the .tgz after extraction
        python = nil,           -- auto-detected (stdlib sqlite3 powers the index query)
        limit = 50,
    },
})
```

Place the cursor on a symbol and press `<leader>qh`, or run `:QtDocs QString::arg` with Tab completion. The reader uses the member anchor when available, preserves signatures and code examples, and opens below the source on narrow screens. Press `gO` to toggle the outline, `gx` to open the local HTML page with its diagrams in your browser, or `q` to close the document.

Use `]l` and `[l` to move between highlighted links, or `]]` and `[[` to move between sections. Enter follows a member or related page in the same window, or opens a local illustration in your image viewer. Use `Ctrl-o` and `Ctrl-i` to go back and forward with the cursor and scroll position restored.

Press `gs` for the current page's member and section picker. Property entries include accessor names such as `setVisible()`. Press `gi` to preview a local figure in Neovim with optional ImageMagick 7 (`magick`) and a terminal supporting half-block characters. Use `n` / `p` to browse, `+` / `-` to zoom, `hjkl` to pan, `0` to fit, `gx` to open the original, and `q` or Esc to return.

> 简体中文文档：每个专题都有 `docs/*.zh-CN.md` 版本，README 中文版见 [README.zh-CN.md](README.zh-CN.md)。

## 🔧 Minimal configuration

```lua
require('qt-assistant').setup({
    build_system = "auto",                    -- "cmake" | "qmake" | "xmake" | "auto"

    qt_tools = {                              -- omit for auto-detection; explicit paths win
        -- designer_path = "E:/install/Qt5.12/5.12.12/msvc2017_64/bin/designer.exe",
        -- uic_path = "...",
        -- qmake_path = "...",
    },

    qt_discovery = {                          -- toolchain auto-broadcast (see docs/TOOLCHAIN.md)
        enabled = true,
        auto_broadcast = true,
    },

    templates = {                             -- host template overrides (see docs/TEMPLATES.md)
        custom_dir = nil,                     -- host template dir (overrides same-name built-ins)
        override = {},                        -- per-template file override
    },

    vcpkg = { enabled = false },              -- vcpkg support
})
```

## 🧪 Tests

```bash
nvim --headless -n -i NONE -u tests/minimal_init.lua -c "lua dofile('tests/run.lua')"
```

## 📄 License

[MIT](LICENSE) © [2774326573](https://github.com/2774326573)

### Managed run controls

After `:QtRun`, use `:QtOutput` to view the process output, `:QtStop` to stop the managed job, `:QtRestart` to launch it again once the old job has exited, or `:QtRunStatus` to see its state and exit code. Closing the output split alone does not stop the process. These commands do not control applications started outside Neovim.
