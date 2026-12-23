<h1 align="center">Qt Assistant for Neovim</h1>

[Project guide (中文)](docs/QtGuide.md) · `:QtSettings` settings · `:QtWizard` new profile · `:QtProfiles` profile manager · `:QtGuide` offline guide

<p align="center">
  <b>Complete Qt C++ development loop inside Neovim — project management · UI Designer · class generation · build · debug</b>
</p>

<p align="center">
  <b>English</b> | <a href="README.zh-CN.md">简体中文</a> | <a href="#screenshots">Screenshots</a>
</p>

<p align="center">
  <a href="https://github.com/2774326573/qt-assistant.nvim/actions/workflows/tests.yml"><img src="https://img.shields.io/github/actions/workflow/status/2774326573/qt-assistant.nvim/tests.yml?branch=main&label=tests&style=flat-square" alt="tests" /></a>
  <img src="https://img.shields.io/badge/Neovim-0.8%2B-green?style=flat-square" alt="Neovim 0.8+" />
  <img src="https://img.shields.io/badge/Lua-100%25-blue?style=flat-square" alt="Lua" />
  <img src="https://img.shields.io/badge/License-MIT-orange?style=flat-square" alt="MIT" />
  <img src="https://img.shields.io/badge/Qt-5.15%20%7C%206.x-41cd52?style=flat-square" alt="Qt" />
</p>

![Edit properties on the left and see where the new Save button fits on the right](docs/screenshots/widgets.png)

Open `:QtInsertWidget` in a form or C++ file. The orange cell marks the new button. [Browse all 58 screenshots](#screenshots).

## ✨ Features

| Feature | Description | Entry |
| --- | --- | --- |
| 🗂 Project management | Create/open Qt projects with standard structure, multi-module workspaces | `:QtNewProject` |
| Widget panel | Inspect properties, choose a parent and preview changes to form XML or C++ | `:QtInsertWidget` |
| Runtime widgets | Create widgets on demand or load external forms | `:QtInsertWidget!` |
| Signals and slots | Connect widgets, inspect existing connections and check queued argument types | `:QtConnect`, `:QtEvents`, `:QtCheckMetaTypes` |
| Offline documentation | Search by symbol, jump to members and view diagrams | `:QtDocs` |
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
    cmd = { "QtAssistant", "QtInsertWidget", "QtWidgets", "QtWidgetProperties", "QtDocs", "QtConnect",
        "QtNewProject", "QtDesigner", "QtBuild", "QtRun" }, -- lazy-load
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

With built-in keymaps enabled, `<leader>qi` opens the widget panel. The screenshots use `keymaps = { prefix = '<leader>Q' }`, which changes the shortcut to `<leader>Qi`. Run `:QtHelp` to see your active mappings.

Use `:QtInsertWidget!` or press `w` in the menu to open the full wizard. It also supports runtime widgets and external forms loaded with QUiLoader. In `:QtWidgets`, press `g` to generate code to create, replace or remove widgets at runtime.

Run `:QtInsertWidget` in a Qt source file or form, or press `a` on a layout in `:QtWidgets`. The panel prefers the current file and shows its target at the top left. Follow the `+` marker on the right. Grid coordinates start at zero.

- Choose a button with `1`, label with `2`, line edit with `3` or any type with `b`. Press `t` to change the text.
- Click a property or select it with `j/k` and press Enter. Use the arrow keys to adjust numbers and `p` to change the parent. Click an empty grid cell to move the draft. Known overlaps are blocked.
- Press `Tab` to browse existing controls with `j/k` and inspect their properties and source locations. Enter selects the enclosing layout. Another `Tab` returns to the draft. Narrow screens show one pane at a time.
- Use `m` to switch between available form and C++ targets and `v` to toggle code preview.
- Press `s` to insert, `a` to insert and add another, or `S` to insert and bind a signal. Changes stay in the buffer and can be undone with `u`. Press `q` or Esc to discard only the current draft.

Opening the panel reads current buffers and related files. It recognizes form XML and common C++ constructors, setters and layout calls. The diagram shows logical positions. Runtime branches, loops and final pixel sizes can differ.

Large forms open with a compact parent tree beneath a local diagram. Press `o` to toggle all controls. Use `Tab` to focus the tree, Space to show or hide a parent's immediate controls, Page Up / Page Down to scroll, and `gg` / `G` to jump to the ends. Press `p` to find a parent directly.

The diagram shows each control's icon and caption, falling back to its name. Select a tree entry to inspect its class, source location and properties on the left. Set `vim.g.qt_assistant_icons = false` to use short text labels without a Nerd Font.

Choosing the main window or its central widget targets the existing central layout when available. An empty main window in a form gets a central widget and layout on first insertion. Toolbars accept widgets. To add a toolbar to the main window, press `b` and choose `QToolBar`.

### Widget and layout properties

Run `:QtWidgetProperties` on a form element, C++ construction line or setter. The property editor stays on the left, with the layout and object tree on the right. In `:QtInsertWidget`, press `e` on the draft or on a selected object in the tree. The same shortcut opens properties in `:QtWidgets`.

Press `Tab` to focus the layout. When editing existing objects, use `j/k` to select another object and Enter to return to its properties. Apply or undo pending edits before changing objects. Below 68 columns, Tab alternates between full-width panes.

Click `▾` or press Enter to expand the choices under the property value. The layout remains visible on the right. Click an option or use the arrow keys and Enter. For flags, click or press Space to toggle each option, then press Enter or click 确定. Esc cancels the selection. Page Up and Page Down scroll long lists.

![Edit the placeholder on the left and preview the new input on the right](docs/screenshots/properties-live.png)

| Key | Action |
| --- | --- |
| `/` · Esc | Filter by property, class or type and clear the filter |
| Space · Enter | Expand a class or compound value, then edit a field, toggle a boolean or select an enum |
| ← / → | Adjust numbers or expand a compound value |
| `m` · `c` | Switch the target file before editing, or copy the other file's value into the active draft |
| `r` · `u` | Remove an explicit setting or undo a staged change |
| `v` · `s` · `q` | Preview the diff, apply to the target buffer or discard changes |

For example, search for `placeholderText` on a QLineEdit. If the C++ column shows the value you want in the form, select the .ui target and press `c`, `v`, then `s`. Save that buffer separately. A C++ setter after `setupUi` still takes precedence at runtime. Reset that setter separately if needed.

Lists and headers take one entry per line. Press Ctrl-s to accept multiline edits. Layout-managed width and height in the two-pane insertion panel set the minimum size in both formats. The first `s` in the property editor updates a new widget draft. Press `s` again in the panel to insert it.

The bundled catalog uses Qt 6.10.1 metadata. Older Qt releases may lack properties or enum values. Only maintainers refreshing the catalog with `python scripts/qt_properties.py` need PySide6. Editing targets explicit XML and standalone literal setters on recognized pointers. Computed expressions, repeated assignments and rich list entries may be read-only. QTimeZone is C++ only. The palette editor sets solid RGB colors by role across all groups. Review the diff before replacing complex fonts, palettes or icon resources.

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

## Screenshots

Expand a group to follow a workflow. These captures use Neovim’s UI grid with a sample project, Tokyo Night and Snacks pickers. Fonts and pickers depend on your configuration.

<details>
<summary><strong>Quick menu and keyboard shortcuts</strong> (3)</summary>

**Open the command menu with `:QtAssistant`**

![Open the command menu with :QtAssistant](docs/screenshots/menu.png)

**Browse commands with `:QtHelp`**

![Browse commands with :QtHelp](docs/screenshots/help.png)

**Press `G` in help to see the active keymaps**

![Press G in help to see the active keymaps](docs/screenshots/keys.png)

</details>

<details>
<summary><strong>Creating projects, modules and classes</strong> (8)</summary>

**Select a project template**

![Select a project template](docs/screenshots/project.png)

**Generate CMake, xmake or both**

![Generate CMake, xmake or both](docs/screenshots/systems.png)

**Choose the C++ standard**

![Choose the C++ standard](docs/screenshots/standard.png)

**Set up Qt Test or GoogleTest**

![Set up Qt Test or GoogleTest](docs/screenshots/testing.png)

**Choose a module type with `:QtAddModule`**

![Choose a module type with :QtAddModule](docs/screenshots/module.png)

**Choose a base class with `:QtCreateClass`**

![Choose a base class with :QtCreateClass](docs/screenshots/class.png)

**Select a form with `:QtEditUi`**

![Select a form with :QtEditUi](docs/screenshots/forms.png)

**Choose a library source in a project with a dependency manifest**

![Choose a library source in a project with a dependency manifest](docs/screenshots/dependencies.png)

</details>

<details>
<summary><strong>Inserting widgets and reviewing code</strong> (6)</summary>

**Press `b` to choose a widget or layout**

![Press b to choose a widget or layout](docs/screenshots/kinds.png)

**Inspect an existing input field with `Tab`**

![Inspect an existing input field with Tab](docs/screenshots/inspect.png)

**Check which grid cell is already occupied**

![Check which grid cell is already occupied](docs/screenshots/conflict.png)

**Press `v` to review the form XML**

![Press v to review the form XML](docs/screenshots/ui-preview.png)

**Review C++ code and the missing header**

![Review C++ code and the missing header](docs/screenshots/cpp-preview.png)

**Press `a` to insert and start the next widget**

![Press a to insert and start the next widget](docs/screenshots/repeat.png)

</details>

<details>
<summary><strong>Large forms, toolbars and narrow windows</strong> (6)</summary>

**Show just eight parents in a 251-item form**

![Show just eight parents in a 251-item form](docs/screenshots/overview.png)

**Press `p` to find a parent by name**

![Press p to find a parent by name](docs/screenshots/parents.png)

**Expand a single grid with Space**

![Expand a single grid with Space](docs/screenshots/branch.png)

**Preview a button on an existing toolbar**

![Preview a button on an existing toolbar](docs/screenshots/toolbar.png)

**Edit properties in a narrow window**

![Edit properties in a narrow window](docs/screenshots/narrow.png)

**Press `Tab` to switch to the layout**

![Press Tab to switch to the layout](docs/screenshots/narrow-tree.png)

</details>

<details>
<summary><strong>Widget management and runtime changes</strong> (13)</summary>

**Browse the form hierarchy with `:QtWidgets`**

![Browse the form hierarchy with :QtWidgets](docs/screenshots/manager.png)

**Inspect the form and C++ values side by side**

![Inspect the form and C++ values side by side](docs/screenshots/properties.png)

**Switch to C++ with `m`**

![Switch to C++ with m](docs/screenshots/properties-cpp.png)

**Choose a QLineEdit echo mode**

![Choose a QLineEdit echo mode](docs/screenshots/properties-choices.png)

**Expand the font settings with Space**

![Expand the font settings with Space](docs/screenshots/properties-font.png)

**Review the form changes with `v`**

![Review the form changes with v](docs/screenshots/properties-diff.png)

**Preview a new read-only input field**

![Preview a new read-only input field](docs/screenshots/properties-new.png)

**Choose a generation mode with `:QtInsertWidget!`**

![Choose a generation mode with :QtInsertWidget!](docs/screenshots/wizard.png)

**Start the five-step wizard**

![Start the five-step wizard](docs/screenshots/wizard-types.png)

**Press `g` in the manager to create, replace or remove a widget at runtime**

![Press g in the manager to create, replace or remove a widget at runtime](docs/screenshots/manage-dynamic.png)

**Choose a trigger for a runtime change**

![Choose a trigger for a runtime change](docs/screenshots/triggers.png)

**Review a runtime change before applying it**

![Review a runtime change before applying it](docs/screenshots/dynamic-preview.png)

**Review the generated QUiLoader code for an external form**

![Review the generated QUiLoader code for an external form](docs/screenshots/loader.png)

</details>

<details>
<summary><strong>Signals, slots and queued connections</strong> (7)</summary>

**Choose a sender with `:QtConnect`**

![Choose a sender with :QtConnect](docs/screenshots/connect.png)

**Choose a signal from the input field**

![Choose a signal from the input field](docs/screenshots/signals.png)

**Select a slot or create a lambda**

![Select a slot or create a lambda](docs/screenshots/slot.png)

**Check the connection and target file**

![Check the connection and target file](docs/screenshots/binding.png)

**Review the generated connect call**

![Review the generated connect call](docs/screenshots/connect-diff.png)

**Inspect existing connections with `:QtEvents`**

![Inspect existing connections with :QtEvents](docs/screenshots/events.png)

**Check custom signal argument types with `:QtCheckMetaTypes`**

![Check custom signal argument types with :QtCheckMetaTypes](docs/screenshots/metatypes.png)

</details>

<details>
<summary><strong>Build, run and debugger diagnostics</strong> (6)</summary>

**Select a local compiler kit with the optional toolchain module**

![Select a local compiler kit with the optional toolchain module](docs/screenshots/kit.png)

**Choose a build mode with `:QtSelectBuildMode`**

![Choose a build mode with :QtSelectBuildMode](docs/screenshots/mode.png)

**Select a CMake preset with `:QtBuildPreset`**

![Select a CMake preset with :QtBuildPreset](docs/screenshots/presets.png)

**Browse project tasks with `:QtScripts`**

![Browse project tasks with :QtScripts](docs/screenshots/scripts.png)

**View the sample application's output with `:QtOutput`**

![View the sample application's output with :QtOutput](docs/screenshots/output.png)

**Use `:QtDebugStatus` to diagnose a missing debug adapter**

![Use :QtDebugStatus to diagnose a missing debug adapter](docs/screenshots/debug.png)

For the optional kit picker, call `require("qt-assistant.core.toolchain").setup()` after plugin setup, then run `:QtSelectKit`.

</details>

<details>
<summary><strong>Offline documentation and diagrams</strong> (7)</summary>

**Search for QBoxLayout with `:QtDocs`**

![Search for QBoxLayout with :QtDocs](docs/screenshots/docs-search.png)

**Go directly to a method with `:QtDocs QString::arg`**

![Go directly to a method with :QtDocs QString::arg](docs/screenshots/docs.png)

**Read QGridLayout alongside the outline.nvim sidebar**

![Read QGridLayout alongside the outline.nvim sidebar](docs/screenshots/outline.png)

**Press `gs` to filter members and sections**

![Press gs to filter members and sections](docs/screenshots/members.png)

**Press `gi` to open a horizontal layout diagram**

![Press gi to open a horizontal layout diagram](docs/screenshots/figure.png)

**Inspect the grid layout example**

![Inspect the grid layout example](docs/screenshots/grid-figure.png)

**Browse the QColor diagrams**

![Browse the QColor diagrams](docs/screenshots/colors.png)

The reader shows excerpts and diagrams from [Qt 6 Documentation](https://doc.qt.io/qt-6/) by The Qt Company and contributors.

</details>

## 🧪 Tests

```bash
nvim --headless -n -i NONE -u tests/minimal_init.lua -c "lua dofile('tests/run.lua')"
```

## 📄 License

[MIT](LICENSE) © [2774326573](https://github.com/2774326573)

### Managed run controls

After `:QtRun`, use `:QtOutput` to view the process output, `:QtStop` to stop the managed job, `:QtRestart` to launch it again once the old job has exited, or `:QtRunStatus` to see its state and exit code. Closing the output split alone does not stop the process. These commands do not control applications started outside Neovim.
