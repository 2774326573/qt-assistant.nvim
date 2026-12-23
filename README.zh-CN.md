<h1 align="center">Neovim Qt 助手</h1>

[项目配置与构建指南](docs/QtGuide.md) · `:QtSettings` 多页设置 · `:QtWizard` 新增方案 · `:QtProfiles` 版本管理 · `:QtGuide` 离线指南

<p align="center">
  <b>在 Neovim 里完成 Qt C++ 开发闭环 —— 工程管理 · UI Designer · 类生成 · 构建 · 调试</b>
</p>

<p align="center">
  <a href="README.md">English</a> | <b>简体中文</b> | <a href="#界面截图">界面截图</a>
</p>

<p align="center">
  <a href="https://github.com/2774326573/qt-assistant.nvim/actions/workflows/tests.yml"><img src="https://img.shields.io/github/actions/workflow/status/2774326573/qt-assistant.nvim/tests.yml?branch=main&label=tests&style=flat-square" alt="tests" /></a>
  <img src="https://img.shields.io/badge/Neovim-0.8%2B-green?style=flat-square" alt="Neovim 0.8+" />
  <img src="https://img.shields.io/badge/Lua-100%25-blue?style=flat-square" alt="Lua" />
  <img src="https://img.shields.io/badge/License-MIT-orange?style=flat-square" alt="MIT" />
  <img src="https://img.shields.io/badge/Qt-5.15%20%7C%206.x-41cd52?style=flat-square" alt="Qt" />
</p>

![左侧编辑控件属性，右侧预览新增的保存按钮](docs/screenshots/widgets.png)

在窗体或 C++ 文件中运行 `:QtInsertWidget`。右侧橙色标记显示新按钮的插入位置。[查看全部 58 张界面截图](#界面截图)。

## ✨ 特性速览

| 功能 | 说明 | 入口 |
| --- | --- | --- |
| 🗂 工程管理 | 标准结构创建/打开 Qt 工程，支持多模块工作区 | `:QtNewProject` |
| 控件面板 | 查看属性、选择父级，预览窗体 XML 或 C++ 改动 | `:QtInsertWidget` |
| 动态控件 | 按需创建控件或加载外部窗体 | `:QtInsertWidget!` |
| 信号槽 | 绑定信号、查看已有连接、检查排队连接的参数类型 | `:QtConnect`、`:QtEvents`、`:QtCheckMetaTypes` |
| 离线文档 | 搜索符号、定位成员、查看插图 | `:QtDocs` |
| 🎨 UI Designer | 创建/编辑 `.ui` 并一键唤起 Qt Designer | `:QtDesigner` |
| ⚙️ 类生成 | 基于 `uic` 从 `.ui` 生成配套 C++ 类 | `:QtCreateClass` |
| 🔨 构建系统 | CMake / qmake / xmake 自动探测，CMake Presets | `:QtBuild` |
| 🐞 调试 | nvim-dap 集成，自动定位可执行文件 | `:QtDebug` |
| 🔌 工具链管理 | 自动探测本机 Qt 工具链，宿主自主选择并持久化 | `:QtSelectKit` |
| 📝 模板自定义 | 模板数据目录化 + 宿主覆盖接口 | [docs/TEMPLATES.zh-CN.md](docs/TEMPLATES.zh-CN.md) |

## 📦 安装

> 仓库全名是 `qt-assistant.nvim`（lazy.nvim 自动识别 `.nvim` 后缀）。

[folke/lazy.nvim](https://github.com/folke/lazy.nvim):

```lua
{
    "2774326573/qt-assistant.nvim",
    cmd = { "QtAssistant", "QtInsertWidget", "QtWidgets", "QtWidgetProperties", "QtDocs", "QtConnect",
        "QtNewProject", "QtDesigner", "QtBuild", "QtRun" }, -- 按需加载
    config = function()
        require('qt-assistant').setup({
            enable_default_keymaps = true,
            keymaps = { prefix = '<leader>Q' }, -- LazyVim 推荐，避免与退出/会话快捷键冲突
            build_system = "auto",          -- CMake -> qmake -> xmake 自动探测
        })
    end
}
```

[wbthomason/packer.nvim](https://github.com/wbthomason/packer.nvim):

```lua
use { '2774326573/qt-assistant.nvim', config = function() require('qt-assistant').setup() end }
```

## 🚀 30 秒上手

```vim
:QtNewProject MyApp widget_app    " 创建工程
:QtNewUi mainwindow               " 新建 UI 并唤起 Designer
:QtCreateClass MainWin main_window mainwindow.ui   " 从 .ui 生成类
:QtBuild                          " 构建
:QtRun                            " 运行
```

快捷键（Leader + q）：`qa` 主界面 · `qp/qo` 工程 · `qu/qe/qd` UI · `qb/qr` 构建/运行。

## 📚 文档

| 文档 | 内容 |
| --- | --- |
| [docs/USAGE.zh-CN.md](docs/USAGE.zh-CN.md) | 全部命令、Keymaps、工作流、调试、xmake、vcpkg、CMake Presets、故障排查 |
| [docs/ARCHITECTURE.zh-CN.md](docs/ARCHITECTURE.zh-CN.md) | 分层架构与模块地图（app / core / ui / templates） |
| [docs/TOOLCHAIN.zh-CN.md](docs/TOOLCHAIN.zh-CN.md) | Qt 工具链自动探测、广播、宿主选择与持久化 |
| [docs/TEMPLATES.zh-CN.md](docs/TEMPLATES.zh-CN.md) | 模板目录、占位符语法、宿主自定义接口 |
| [docs/NEW_FEATURES.md](docs/NEW_FEATURES.md) | 特性迭代记录 |

### 快捷菜单与控件面板

运行 `:QtAssistant` 打开中文菜单。按对应的字母、用方向键选择后回车，或直接点击。菜单内 `A` 构建并运行，`q` 关闭菜单。

启用内置快捷键时，默认按 `<leader>qi` 打开控件面板。截图使用 `keymaps = { prefix = '<leader>Q' }`，对应 `<leader>Qi`。用 `:QtHelp` 可查看实际生效的按键。

运行 `:QtInsertWidget!` 或在菜单里按 `w` 打开完整向导，可以创建动态控件，也可以通过 QUiLoader 加载外部窗体。在 `:QtWidgets` 中按 `g` 可生成运行时创建、替换或移除控件的代码。

在 Qt 源文件或 `.ui` 中运行 `:QtInsertWidget`，或在 `:QtWidgets` 中选中布局按 `a`。面板优先向当前文件插入，左上角显示目标文件。右侧用 `+` 标出插入位置，网格行列从 0 开始。

- `1` 按钮、`2` 标签、`3` 单行输入框，`b` 查看全部类型，`t` 修改文本。
- 点击属性或用 `j/k` 选择后回车编辑。左右方向键微调数值，`p` 搜索父级。点击右侧空单元格可指定网格位置，已知占用范围会阻止重叠插入。
- `Tab` 进入右侧结构树，用 `j/k` 查看已有控件的属性和源码位置。回车选择所在布局，或再按 `Tab` 返回草稿。窄屏下两栏交替显示。
- `m` 在可用的 `.ui` 与 C++ 目标间切换，`v` 查看生成代码或返回布局。
- `s` 插入，`a` 插入后继续添加，`S` 插入并绑定信号。仅修改缓冲区，`u` 撤销。用 `q` 或 `Esc` 放弃当前草稿，之前插入的控件会保留。

面板打开时读取当前缓冲区及关联文件，识别 `.ui`、常见 C++ 控件创建、属性设置与布局调用。预览展示逻辑位置，运行时分支、循环和最终像素尺寸可能与示意不同。

大界面自动切换到父级总览。上方显示插入点附近的布局与可见范围，下方保留主窗口、中心控件、中心布局、子布局、工具栏等父级。按 `o` 切换总览与全部控件。按 `Tab` 进入结构树，空格展开或收起当前父级的直属控件，`PageUp/PageDown` 翻页，`gg/G` 跳到首尾。

预览格用图标表示控件类型，优先显示控件文字，缺少文字时显示名称。结构树保留对象名，选中后可在左侧查看类名、源码位置和属性。如果终端没有 Nerd Font，设置 `vim.g.qt_assistant_icons = false` 可改用单字标识。

选择主窗口或中心控件时，会优先使用已有的中心布局。空白 `.ui` 主窗口首次添加普通控件时会创建中心控件和布局。工具栏接受普通控件，布局请选择中心区域或子布局。要新建工具栏，按 `b` 选择 `QToolBar`，它会挂在主窗口下。

### 控件与布局属性

在 `.ui` 元素、C++ 构造或属性设置语句上执行 `:QtWidgetProperties`。左侧编辑属性，右侧显示布局和控件树。使用 `:QtInsertWidget` 时，在新增草稿或已有控件上按 `e` 都会在左侧打开完整属性。控件管理器 `:QtWidgets` 也支持 `e`。

按 `Tab` 聚焦右侧布局。编辑已有控件时，按 `j/k` 选择其他控件，回车返回左侧编辑。切换控件前请先应用或撤回当前改动。窗口不足 68 列时，按 `Tab` 交替显示两栏。

点击属性值旁的 `▾` 或按回车，选项会在值列下方原位展开，右侧布局保持可见。用鼠标或 `↑/↓` 选中单项，按回车确认。多选时点击选项或按空格勾选，最后点击「确定」或按回车。`Esc` 放弃本次选择，`PageUp/PageDown` 可翻页。

![左侧编辑占位文字，右侧实时预览新输入框](docs/screenshots/properties-live.png)

| 按键 | 操作 |
| --- | --- |
| `/`、Esc | 按属性名、类名或类型搜索，清除搜索 |
| 空格、回车 | 展开类或复合属性，编辑子项、切换布尔值或选择枚举 |
| ← / → | 微调数值或展开复合属性 |
| `m`、`c` | 修改前切换目标文件，或把另一侧的值复制到当前草稿 |
| `r`、`u` | 移除显式设置，或撤回选中属性的本次修改 |
| `v`、`s`、`q` | 预览差异、应用到目标缓冲区、取消 |

例如，选中 QLineEdit 后搜索 `placeholderText`。如果右侧显示了 C++ 设置的占位文字，选择 .ui 目标，依次按 `c`、`v`、`s` 即可复制、预览和应用。记得保存目标缓冲区。运行时 `setupUi` 后的 C++ 赋值仍会覆盖窗体值，若要让窗体值生效，可单独重置对应的 C++ 设置。

列表和表头每行一项，多行编辑按 Ctrl-s 确定。双栏面板中受布局管理的控件，快捷宽高在两种格式下都表示最小尺寸。在新控件的属性编辑器中按 `s` 只更新草稿，返回面板后再按 `s` 才插入。

内置属性目录取自 Qt 6.10.1，旧版 Qt 可能缺少部分属性或枚举。仅维护者运行 `python scripts/qt_properties.py` 刷新目录时需要 PySide6。编辑器支持显式 XML 属性，以及可识别指针上独立成行的常量设置语句。计算表达式、重复赋值和带图标的复杂列表项可能只读。QTimeZone 仅支持 C++。调色板按角色为各状态设置同一 RGB 纯色，替换复杂字体、调色板或图标资源前请检查差异。

### 离线文档 :QtDocs（开箱即用）

`setup()` 时自动 bootstrap（异步，不阻塞启动）：

- 首次运行自动下载 Qt 6 离线文档集（~190MB，Kapeli 官方源）并解压到 `stdpath("data")/qt-docsets/`
- 自动预克隆 [outline.nvim](https://github.com/hedyhli/outline.nvim)（直连失败自动切换 gh-proxy 镜像），打开文档时显示标题大纲侧边栏
- 检查 markdown treesitter 解析器（缺失且有 nvim-treesitter 时自动 `:TSInstall markdown`）
- 全部幂等：已就绪的项直接跳过；单项失败只提示，不影响其他功能

```lua
require('qt-assistant').setup({
    docs = {
        docset_path = nil,      -- 默认 stdpath("data")/qt-docsets/Qt.docset
        docset_url = "https://kapeli.com/feeds/Qt.tgz",
        auto_bootstrap = true,  -- false 则完全手动
        keep_archive = false,   -- 解压后删除 .tgz 省空间
        python = nil,           -- 自动探测 (标准库 sqlite3 查询索引)
        limit = 50,
    },
})
```

光标放在符号上按 `<leader>qh`，或运行 `:QtDocs QString::arg`（支持 Tab 补全）。阅读器优先跳到文档中的成员锚点，保留函数签名、表格内容和示例代码。窗口较窄时在下方打开，宽窗口并排显示。

例如，运行 `:QtDocs QWidget` 选中类名，按 `]l` 移到 `More...`，回车就能跳到详细说明。在正文中打开 `QLabel` 后，按 `Ctrl-o` 回到原来的阅读位置。

| 文档窗口按键 | 操作 |
|---|---|
| `gs` | 查找本页的成员和章节。输入 `setVisible` 可定位到对应的 `visible` 属性说明 |
| `gi` | 在 Neovim 里预览当前或下一张插图 |
| `]l` / `[l` | 移到下一个或上一个链接 |
| `]]` / `[[` | 移到下一节或上一节 |
| 回车 | 跳到对应成员、在当前窗口打开关联页面，或用系统看图工具打开本地插图 |
| `Ctrl-o` / `Ctrl-i` | 后退或前进，恢复光标和滚动位置 |
| `gO` | 切换文档大纲 |
| `gx` | 在浏览器中打开本地 HTML 原文，查看完整排版 |
| `q` | 关闭文档并返回代码窗口 |

终端插图预览使用可选的 ImageMagick 7（`magick`）和半块字符，建议开启真彩色。预览中按 `n` / `p` 切图，`+` / `-` 缩放，`hjkl` 平移，`0` 恢复全图。按 `gx` 打开原图，按 `q` 或 Esc 回到正文。没有 ImageMagick 时仍可在正文的插图链接上按回车查看原图。

> 英文文档：每篇专题都有 `docs/*.md` 英文版；English README: [README.md](README.md)。

## 🔧 最小配置参考

```lua
require('qt-assistant').setup({
    build_system = "auto",                    -- "cmake" | "qmake" | "xmake" | "auto"

    qt_tools = {                              -- 不填则自动探测; 显式路径优先
        -- designer_path = "E:/install/Qt5.12/5.12.12/msvc2017_64/bin/designer.exe",
        -- uic_path = "...",
        -- qmake_path = "...",
    },

    qt_discovery = {                          -- 工具链自动广播 (详见 docs/TOOLCHAIN.zh-CN.md)
        enabled = true,
        auto_broadcast = true,
    },

    templates = {                             -- 模板宿主自定义 (详见 docs/TEMPLATES.zh-CN.md)
        custom_dir = nil,                     -- 宿主模板目录 (覆盖同名内置)
        override = {},                        -- 单模板文件级覆盖
    },

    vcpkg = { enabled = false },              -- vcpkg 支持
})
```

### 排队连接的自定义参数

在含有 `connect` 的 C++ 文件运行 `:QtCheckMetaTypes`。显式指定
`Qt::QueuedConnection` 或 `Qt::BlockingQueuedConnection` 时，如果参数是项目内
能识别的结构体或类，且没有找到显式 `qRegisterMetaType`，会在连接处显示警告。
选择该项可查看声明和注册示例；插件不会改源码。已有的 `:QtCheckConnections`
也会报出这类风险。`:QtRun` 捕获到 Qt 的 `Cannot queue arguments of type`
运行时警告时，会按类型提醒一次并给出注册示例。这也能提示实际跨线程的
`AutoConnection`，前提是 Qt 的警告出现在插件捕获的输出中。

这是静态提示，不是运行时判定。不会根据 `AutoConnection` 猜测线程关系，
也不会强行判断复杂重载、别名、模板或外部库；Qt 6 类型化连接可能自动注册。
项目源码扫描有文件数、大小和目录深度限制，会跳过常见构建及依赖目录；
注册调用的实际执行顺序仍需确认。示例参见 [Qt 官方说明](https://doc.qt.io/qt-6/qtcore-threads-queuedcustomtype-example.html)。

真实 Qt5 验收：`cmake -S tests/fixtures/metatype -B /tmp/qt-metatype`、
`cmake --build /tmp/qt-metatype`，然后运行
`nvim --headless -n -i NONE -u tests/minimal_init.lua -l tests/metatypes_acceptance.lua /tmp/qt-metatype/QtMetatypeProbe`。

## 界面截图

展开下方分组可按操作顺序查看截图。截图采自 Neovim 的界面网格，使用示例工程、Tokyo Night 主题和 Snacks 选择器。字体与选择器外观随配置而异。

<details>
<summary><strong>快捷菜单与按键</strong> (3)</summary>

**用 `:QtAssistant` 打开快捷菜单**

![用 :QtAssistant 打开快捷菜单](docs/screenshots/menu.png)

**用 `:QtHelp` 查看命令**

![用 :QtHelp 查看命令](docs/screenshots/help.png)

**在帮助中按 `G` 查看当前生效的快捷键**

![在帮助中按 G 查看当前生效的快捷键](docs/screenshots/keys.png)

</details>

<details>
<summary><strong>创建工程、模块和类</strong> (8)</summary>

**选择工程模板**

![选择工程模板](docs/screenshots/project.png)

**选择 CMake、xmake 或同时生成两套构建文件**

![选择 CMake、xmake 或同时生成两套构建文件](docs/screenshots/systems.png)

**选择 C++ 标准**

![选择 C++ 标准](docs/screenshots/standard.png)

**选择 Qt Test 或 GoogleTest**

![选择 Qt Test 或 GoogleTest](docs/screenshots/testing.png)

**用 `:QtAddModule` 选择模块类型**

![用 :QtAddModule 选择模块类型](docs/screenshots/module.png)

**用 `:QtCreateClass` 选择类模板**

![用 :QtCreateClass 选择类模板](docs/screenshots/class.png)

**用 `:QtEditUi` 选择窗体**

![用 :QtEditUi 选择窗体](docs/screenshots/forms.png)

**在带依赖清单的工程中选择第三方库来源**

![在带依赖清单的工程中选择第三方库来源](docs/screenshots/dependencies.png)

</details>

<details>
<summary><strong>插入控件与预览代码</strong> (6)</summary>

**按 `b` 选择控件或布局**

![按 b 选择控件或布局](docs/screenshots/kinds.png)

**按 `Tab` 查看已有输入框的属性和源码位置**

![按 Tab 查看已有输入框的属性和源码位置](docs/screenshots/inspect.png)

**检查网格位置冲突**

![检查网格位置冲突](docs/screenshots/conflict.png)

**按 `v` 预览将写入 .ui 的 XML**

![按 v 预览将写入 .ui 的 XML](docs/screenshots/ui-preview.png)

**预览 C++ 代码和需要补充的头文件**

![预览 C++ 代码和需要补充的头文件](docs/screenshots/cpp-preview.png)

**按 `a` 插入后继续添加下一个控件**

![按 a 插入后继续添加下一个控件](docs/screenshots/repeat.png)

</details>

<details>
<summary><strong>大窗体、工具栏与窄屏</strong> (6)</summary>

**251 个节点的窗体精简为 8 个父级**

![251 个节点的窗体精简为 8 个父级](docs/screenshots/overview.png)

**按 `p` 搜索主窗口、中心控件、布局或工具栏**

![按 p 搜索主窗口、中心控件、布局或工具栏](docs/screenshots/parents.png)

**按空格展开单个网格布局**

![按空格展开单个网格布局](docs/screenshots/branch.png)

**在已有工具栏上预览新按钮**

![在已有工具栏上预览新按钮](docs/screenshots/toolbar.png)

**窄屏下编辑属性**

![窄屏下编辑属性](docs/screenshots/narrow.png)

**按 `Tab` 切换到布局视图**

![按 Tab 切换到布局视图](docs/screenshots/narrow-tree.png)

</details>

<details>
<summary><strong>控件管理与动态生成</strong> (13)</summary>

**用 `:QtWidgets` 查看控件层级**

![用 :QtWidgets 查看控件层级](docs/screenshots/manager.png)

**查看窗体属性与 C++ 覆盖值**

![查看窗体属性与 C++ 覆盖值](docs/screenshots/properties.png)

**按 `m` 切换到 C++**

![按 m 切换到 C++](docs/screenshots/properties-cpp.png)

**选择输入框回显模式**

![选择输入框回显模式](docs/screenshots/properties-choices.png)

**按空格展开字体设置**

![按空格展开字体设置](docs/screenshots/properties-font.png)

**按 `v` 检查窗体修改**

![按 v 检查窗体修改](docs/screenshots/properties-diff.png)

**预览新增的只读输入框**

![预览新增的只读输入框](docs/screenshots/properties-new.png)

**用 `:QtInsertWidget!` 选择生成方式**

![用 :QtInsertWidget! 选择生成方式](docs/screenshots/wizard.png)

**进入五步控件向导**

![进入五步控件向导](docs/screenshots/wizard-types.png)

**在管理器中按 `g` 选择运行时创建、替换或移除控件**

![在管理器中按 g 选择运行时创建、替换或移除控件](docs/screenshots/manage-dynamic.png)

**选择初始化、控件信号或自定义信号作为触发条件**

![选择初始化、控件信号或自定义信号作为触发条件](docs/screenshots/triggers.png)

**确认前检查动态控件的代码差异**

![确认前检查动态控件的代码差异](docs/screenshots/dynamic-preview.png)

**预览用 QUiLoader 加载外部 .ui 的代码**

![预览用 QUiLoader 加载外部 .ui 的代码](docs/screenshots/loader.png)

</details>

<details>
<summary><strong>信号槽、事件与排队连接</strong> (7)</summary>

**用 `:QtConnect` 选择发送信号的控件**

![用 :QtConnect 选择发送信号的控件](docs/screenshots/connect.png)

**选择输入框信号**

![选择输入框信号](docs/screenshots/signals.png)

**选择槽函数或新建 Lambda**

![选择槽函数或新建 Lambda](docs/screenshots/slot.png)

**核对连接和目标文件**

![核对连接和目标文件](docs/screenshots/binding.png)

**查看生成的 connect 语句**

![查看生成的 connect 语句](docs/screenshots/connect-diff.png)

**用 `:QtEvents` 查看已有连接**

![用 :QtEvents 查看已有连接](docs/screenshots/events.png)

**用 `:QtCheckMetaTypes` 检查自定义参数类型**

![用 :QtCheckMetaTypes 检查自定义参数类型](docs/screenshots/metatypes.png)

</details>

<details>
<summary><strong>构建、运行与调试检查</strong> (6)</summary>

**在可选工具链模块中选择本地 Qt 编译套件**

![在可选工具链模块中选择本地 Qt 编译套件](docs/screenshots/kit.png)

**用 `:QtSelectBuildMode` 选择构建模式**

![用 :QtSelectBuildMode 选择构建模式](docs/screenshots/mode.png)

**用 `:QtBuildPreset` 选择 CMake 预设**

![用 :QtBuildPreset 选择 CMake 预设](docs/screenshots/presets.png)

**用 `:QtScripts` 查看工程脚本**

![用 :QtScripts 查看工程脚本](docs/screenshots/scripts.png)

**用 `:QtOutput` 查看示例程序的运行输出**

![用 :QtOutput 查看示例程序的运行输出](docs/screenshots/output.png)

**用 `:QtDebugStatus` 排查缺少调试适配器的问题**

![用 :QtDebugStatus 排查缺少调试适配器的问题](docs/screenshots/debug.png)

如需工具链选择器，在插件初始化后调用 `require("qt-assistant.core.toolchain").setup()`，再执行 `:QtSelectKit`。

</details>

<details>
<summary><strong>离线文档与插图</strong> (7)</summary>

**用 `:QtDocs` 搜索 QBoxLayout**

![用 :QtDocs 搜索 QBoxLayout](docs/screenshots/docs-search.png)

**用 `:QtDocs QString::arg` 直接定位函数**

![用 :QtDocs QString::arg 直接定位函数](docs/screenshots/docs.png)

**配合 outline.nvim 浏览 QGridLayout 章节**

![配合 outline.nvim 浏览 QGridLayout 章节](docs/screenshots/outline.png)

**按 `gs` 筛选本页成员和章节**

![按 gs 筛选本页成员和章节](docs/screenshots/members.png)

**按 `gi` 查看水平布局插图**

![按 gi 查看水平布局插图](docs/screenshots/figure.png)

**查看网格布局示例**

![查看网格布局示例](docs/screenshots/grid-figure.png)

**浏览 QColor 的多张插图**

![浏览 QColor 的多张插图](docs/screenshots/colors.png)

阅读器中展示的节选和插图来自 The Qt Company 及贡献者编写的 [Qt 6 文档](https://doc.qt.io/qt-6/)。

</details>

## 🧪 测试

```bash
nvim --headless -n -i NONE -u tests/minimal_init.lua -c "lua dofile('tests/run.lua')"
```

## 📄 License

[MIT](LICENSE) © [2774326573](https://github.com/2774326573)

### LazyVim 快捷键冲突

LazyVim 使用 `<leader>qq` 退出 Neovim，`<leader>qd` 等用于会话管理。
Qt 助手历史默认前缀为 `<leader>q`；在 LazyVim 中请配置
`keymaps = { prefix = '<leader>Q' }`，让 Qt 助手使用 `Space Q...`，
避免覆盖 LazyVim 的退出和会话操作。原有默认前缀保持兼容。

### QtHelp 快捷键帮助与宿主配置

`:QtHelp` 现在读取 Neovim 实际注册的 Qt 快捷键及其描述，而非写死 `<leader>q`。
因此在 `qt-cpp-nvim-config` 中会显示 `<leader>Q` 的真实绑定；
`<leader>Qh` 显示为 Qt 离线文档，`<leader>QH` 才是命令帮助。
当前缓冲区已生效的 Qt 局部快捷键也会显示，未注册的按键不会列入。

### 添加普通类或独立头文件

- `:QtCreateClass MyClass plain`：生成不依赖 Qt 的 C++ 源文件和头文件。
- `:QtCreateClass MyHeader header`：只生成头文件，不生成同名 .cpp。
- `:QtNewWidget MyWidget`：生成 QWidget 子类；不带类名时仍固定创建 QWidget。
- 使用已有 .ui 时按实际文件名引用 `ui_<文件名>.h`。CMake 项目由构建生成该头文件；不会在源目录提前生成它。
- 已识别的模块直接登记生成文件；普通 CMake 工程只在目标唯一时自动登记。目标不明确时会提醒你手动登记，不会把同一组文件加到多个目标。
- 移动或复制到需要新网格坐标的布局、改变滚动区或选项卡容器的内容结构，请在 Qt Designer 操作。

测试入口：`nvim --headless -n -i NONE -u tests/minimal_init.lua -l tests/catalog_acceptance.lua /path/to/isolated-test-directory`。

### DAP 断点验收

在有 nvim-dap、GDB 14+（推荐 16+）/ LLDB DAP 或 CodeLLDB 的独立测试环境里，构建仓库自带 Qt5 Core 样例：

```sh
cmake -S tests/fixtures/dap -B tests/fixtures/dap/build -DCMAKE_BUILD_TYPE=Debug
cmake --build tests/fixtures/dap/build --config Debug
nvim --headless -n -i NONE -u tests/minimal_init.lua -l tests/dap_acceptance.lua tests/fixtures/dap /absolute/path/to/nvim-dap
```

完整检查通过 `:QtDebug` 启动，验证断点停在源文件指定行、单步前后变量分别为 41 和 42，随后正常退出。
可传 `--binding-only` 只验收调试器是否接受并绑定断点；不能把这种结果当成真实停住或单步通过。
