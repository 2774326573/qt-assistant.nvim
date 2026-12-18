<h1 align="center">Neovim Qt 助手</h1>

<p align="center">
  <b>在 Neovim 里完成 Qt C++ 开发闭环 —— 工程管理 · UI Designer · 类生成 · 构建 · 调试</b>
</p>

<p align="center">
  [English](README.md) | **简体中文**
</p>

<p align="center">
  <a href="https://github.com/2774326573/qt-assistant.nvim/actions/workflows/tests.yml"><img src="https://img.shields.io/github/actions/workflow/status/2774326573/qt-assistant.nvim/tests.yml?branch=main&label=tests&style=flat-square" alt="tests" /></a>
  <img src="https://img.shields.io/badge/Neovim-0.8%2B-green?style=flat-square" alt="Neovim 0.8+" />
  <img src="https://img.shields.io/badge/Lua-100%25-blue?style=flat-square" alt="Lua" />
  <img src="https://img.shields.io/badge/License-MIT-orange?style=flat-square" alt="MIT" />
  <img src="https://img.shields.io/badge/Qt-5.15%20%7C%206.x-41cd52?style=flat-square" alt="Qt" />
</p>

---

## ✨ 特性速览

| 功能 | 说明 | 入口 |
| --- | --- | --- |
| 🗂 工程管理 | 标准结构创建/打开 Qt 工程，支持多模块工作区 | `:QtNewProject` |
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
    cmd = { "QtAssistant", "QtNewProject", "QtDesigner", "QtBuild", "QtRun" }, -- 按需加载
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
| [docs/TOOLCHAIN.zh-CN.md](docs/TOOLCHAIN.md) | Qt 工具链自动探测、广播、宿主选择与持久化 |
| [docs/TEMPLATES.zh-CN.md](docs/TEMPLATES.zh-CN.md) | 模板目录、占位符语法、宿主自定义接口 |
| [docs/NEW_FEATURES.md](docs/NEW_FEATURES.md) | 特性迭代记录 |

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

使用：光标放在符号上按 `<leader>qh`，或 `:QtDocs <符号>`（Tab 补全）；页面在 nvim 内以 markdown 渲染（表格/代码围栏），大纲树可跳转。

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
