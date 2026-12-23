# Qt 助手 · 项目配置与构建指南

在下方选一行按回车，gg 回目录，/ 搜索，n 查找下一处，q 关闭。
也可直接执行 `:QtGuide cmake`。命令后按 Tab 补全章节名。

- `start`    第一次打开项目，找到构建入口
- `custom`   团队模板、个人配置与快捷键
- `xmake`    xmake.lua、目标、增量构建和测试
- `cmake`    CMakeLists.txt、预设、Ninja 与 Visual Studio
- `ps1`      PowerShell 脚本、参数、错误处理和编辑器接入
- `versions` Qt 5 / 6、Debug / Release、架构、后端与发布版本
- `debug`    F5、运行目录和运行库
- `faq`      排查编译慢、找不到 Qt、启动了旧程序

## start 从已有项目开始

**在配置中心完成第一次构建**

1. 打开工程中的源码，执行 `:QtSettings`，先核对右侧项目根目录。也可以从 `:QtAssistant` 按 g 进入。
2. 配置中心使用居中双栏浮窗。Tab 切换两栏，j/k 移动，回车进入页面或修改字段。启用鼠标后可直接单击。? 打开指南，Esc 逐层返回。光标位于指南的代码块中时，yc 复制到无名寄存器，再按 p 粘贴。
3. `:QtWizard` 依次选择名称、入口和模式。已有团队脚本就选 script。新增后检查构建目录、目标和参数，参数用 JSON 字符串数组。
4. 选择“预览并构建当前方案”。每行 JSON 数组代表一条命令，第一项是程序，后面是参数。取消预览不会启动构建。确认项目与脚本可信后再执行，使用 `:copen` 查看输出。
5. Ctrl-S 显示差异，确认后保存。首次打开时的 default 是一个草稿，只有在“多版本管理”选中“设为默认”并保存，才会改变 `:QtBuild` 的行为。
6. `:QtProfiles` 选择已有方案后可复制、重命名、设为默认或删除。要撤销接管，选择“恢复插件原有构建流程”后保存。退出时按 q 或 Esc 检查未保存更改。

**以项目脚本为入口**

- 选择 script 后，在“脚本管理”填写相对路径，例如 `tools/build_vision.ps1`。参数填 `["-Mode","{mode}"]`。项目必须支持该参数。
- 复制成发布方案时，可在此示例中改为 `["-Vision","both","-Mode","release"]`。发布方案建议手动预览执行，避免将安装、发布或清理命令设为默认。
- `{mode}` 对应 debug、release、releasedbg、minsizerel。脚本或配置参数还支持 `{root}`、`{name}`、`{target}`。参数按项传递，不展开 shell 表达式。
- PowerShell 脚本在 Windows 使用 powershell.exe，其他平台使用 pwsh。Shell 使用 bash。Windows 批处理仅支持无参数调用。

**直接使用构建系统**

- CMake 选择生成器、目标和工具链。Xmake 可在参数里填写 `["-a","x64"]`。直接构建会先配置，要求严格控制重配时机时可改用项目脚本。
- qmake 在目标栏填写 .pro 路径，选择 Debug 或 Release，按工具链指定 nmake、mingw32-make 或 make。
- 为不同方案使用独立的 `build/{name}/{mode}`。显式 Qt 根目录会设置构建子进程的 QTDIR 和 PATH。Qt 版本与编译器架构需匹配。
- “调试配置”启动已编译的程序，需要已注册的 nvim-dap 适配器。此处的调试入口独立于项目 F5 和插件原有的 QtRun。
- 方案保存在本机 Neovim 数据目录的 qt-assistant/profiles 下，按项目根目录区分。“项目设置”可查看实际路径。环境变量和参数明文保存，请勿写入凭据。

**已有工程的终端检查**

1. 在仓库根目录启动 `nvim .`。先读 README、docs 和项目现有的构建脚本。
2. 执行 `:QtDoctor` 检查环境。用 `:QtHelp` 查命令，`:QtDocs` 查 Qt API。
3. 按下表选择入口。已有团队脚本时先看脚本参数，避免编辑器绕过配置步骤。
4. 先在终端构建一次，记录目标、输出文件和模式。再用编辑器构建，比对输出。
5. 没有改文件时再构建一次。检查编译行、链接行和 EXE 时间，部署步骤可能仍然运行。

| 根目录文件 | 首先看什么 | 常用入口 |
|---|---|---|
| xmake.lua | target、option、includes 和 mk/ | `:QtBuild Release` |
| CMakeLists.txt | find_package、add_executable、子目录 | `:QtBuild Debug` |
| CMakePresets.json | configurePresets、buildPresets | `:QtBuildPreset` |
| *.pro | QT、TARGET、SOURCES 和对应的 qmake | `:QtSelectBuildSystem` |
| tools/*.ps1 | param、默认模式、是否清理或安装 | `Get-Help .\tools\build.ps1 -Full` |

同一目录有多套构建入口时用 `:QtSelectBuildSystem` 选择。`:QtSelectBuildMode` 选择构建模式。
`:QtSelectKit` 选择当前编辑器的 Qt 工具链。独立终端、项目脚本和已有缓存也要核对。
以下示例以 Windows PowerShell 为主。Demo、磁盘路径、目标名都要替换为本项目实际值。

本文提到的 QtSelectKit、QtRestore、QtGenerateCMakePresets、QtTest 和 QtLsp 属于可选宿主扩展。用 `:echo exists(":QtSelectKit")` 等命令检查。仅安装插件时，可以在配置中心指定 Qt 根目录，使用 QtCMakePresets 或直接运行下文的终端命令。

## custom 团队配置和个人定制

| 范围 | 适合维护的内容 | 共享方式 |
|---|---|---|
| 项目 | xmake.lua、CMakeLists.txt、工具脚本、测试与安装规则 | 入库 |
| 编辑器 | .nvim.lua、.vscode/tasks.json、launch.json、生成模板 | 共享相对路径和命令 |
| 个人 | CMakeUserPresets.json、.nvim.local.lua、.env、*.local.code-workspace | 在项目 .gitignore 中忽略 |

在 Neovim 用 `:echo stdpath('config')` 找到配置根目录。`:set exrc?` 检查项目配置加载开关。
先审阅 .nvim.lua，确认可信再授权。文件更改后可能需要重新信任。项目文件可以执行代码。
.nvim.local.lua 和 .env 需要项目显式支持才会加载。密钥不要写进共享配置或命令示例。

例如，项目已加载 .nvim.local.lua 时，可以在其中给 C++ 缓冲区添加一个个人快捷键。

```lua
vim.api.nvim_create_autocmd("FileType", {
  pattern = { "cpp", "c" },
  group = vim.api.nvim_create_augroup("MyQtKeys", { clear = true }),
  callback = function(event)
    vim.keymap.set("n", "<leader>qb", "<cmd>QtBuild Release<cr>",
      { buffer = event.buf, desc = "Qt Release" })
  end,
})
```

先用 `:verbose nmap <leader>qb` 检查冲突。调试键可用 `:verbose nmap <F5>` 查看来源。
要给团队改默认值，修改项目脚本或模板。只为自己改路径，优先设置用户环境变量或用户预设。

**带有 tools/generate_editors.ps1 的项目**（例如 DC_Touch）

```powershell
.\tools\generate_editors.ps1                      # 只补缺失文件
.\tools\generate_editors.ps1 -Check               # 检查差异，不写文件
.\tools\generate_editors.ps1 -Editor VSCode -WhatIf -Force
```

只生成 Neovim 配置用 `-Editor Neovim`。团队模板在 tools/editor-templates/。
先查看 git diff，保存自己的改动，再按需使用 -Force。它会覆盖所选的生成文件。
没有这个脚本的工程直接维护自身配置即可。Qt 助手不会为所有工程安装这些文件。

## xmake 目标与增量构建

**离线速查**　配置中心 → 使用文档 → 构建参考手册，或执行 `:QtReference`。

- `:QtReference add_deps` 查询函数，`:QtReference xmake addeps` 模糊搜索。
- `:QtReference cmake function`、`:QtReference macro` 查看 CMake 函数与宏定义。
- `:QtReference CMAKE_SOURCE_DIR` 查变量，`:QtReference TARGET_FILE` 查生成器表达式。
- `:QtReference qt_add_qml_module` 查 Qt 扩展。Qt 与 Xmake 中文速查收录常用条目，CMake 原文取自本机安装。
- 在 xmake.lua、含 xmake.lua 项目的 mk/*.lua、CMakeLists.txt 或 *.cmake 中，把光标移到名称上按 K。已有自定义缓冲区映射时请用命令查询。
- Enter 看详情，y 复制示例、语法或名称，r 打开关联条目，q / Esc 关闭。详情内可用 / 搜索。
- 项目自己声明的函数和宏请用 LSP 或源码跳转。手册不执行项目文件。


**输入补全与覆盖范围**

- Xmake、Qt SDK 的注册索引和手写示例与 K 帮助共用。生成条目显示作用域或签名，省略号代表参数列表不完整。项目自定义接口仍由 LSP 提供。
- 在 xmake.lua 中输入 incl、set_ver、os. 或 target: 可以查看候选。CMakeLists.txt 与 .cmake 文件支持 CMake 命令、变量和 Qt 宏。
- 使用 blink.cmp 时注册 `sources.providers.qt_build = {name="Qt Build", module="qt-assistant.completion"}`。将 qt_build 加到 lua 和 cmake 的 per_filetype 列表并保留已有来源。
- 维护者可在插件根目录执行 `.\scripts\reference-index.ps1 -QtDir $env:QTDIR`，从本机 Xmake 安装和指定 Qt SDK 刷新索引。会替换对应的 docs/*-api.txt，请检查差异后重启编辑器。

新建最小 Qt Widgets 工程时，在 xmake.lua 中写入以下内容，并准备 src/main.cpp。

```lua
add_rules("mode.debug", "mode.release")
target("Demo")
    add_rules("qt.widgetapp")
    add_files("src/*.cpp", "src/*.ui")
    add_files("src/window.h") -- 仅在存在该 Q_OBJECT 头时添加
    set_targetdir("$(builddir)/$(plat)/$(arch)/$(mode)")
```

先用 `xmake show -l targets` 找到目标。Qt 根目录应包含 bin/qmake.exe。
以下命令从项目根目录执行，QTDIR 需要指向已安装的 Qt kit。

```powershell
xmake f -m debug -a x64 "--qt=$env:QTDIR"
xmake build Demo
xmake run Demo
xmake show -t Demo
```

只有切换参数或工具链时才需要重新配置。重复构建直接执行 `xmake build Demo`。
`xmake build -v Demo` 查看命令。工程注册了测试时用 `xmake test`，另有测试脚本时按仓库说明运行。
安装之前先检查 install 钩子及目标路径，示例为 `xmake install -o dist Demo`。

- `option` 定义项目选项，`get_config` 读取配置，`add_deps` 引入其他目标。
- 构建指定目标仍会构建其依赖。检查 includes 指向的 mk/*.lua，尤其是 after_build 和 after_install。
- 不要在日常任务里固定加入 clean、强制重建或每次变化的全局时间宏。
- `--vision` 是部分项目自定义的选项。只有 xmake.lua 声明后才能使用。

## cmake 配置、构建与预设

最小 CMakeLists.txt 示例，支持 Qt 5 和 Qt 6。假定 src/main.cpp 已存在。

```cmake
cmake_minimum_required(VERSION 3.21)
project(Demo LANGUAGES CXX)
set(CMAKE_CXX_STANDARD 17)
set(CMAKE_AUTOMOC ON)
set(CMAKE_AUTOUIC ON)
set(CMAKE_AUTORCC ON)
find_package(QT NAMES Qt6 Qt5 REQUIRED COMPONENTS Widgets)
find_package(Qt${QT_VERSION_MAJOR} REQUIRED COMPONENTS Widgets)
add_executable(Demo src/main.cpp)
target_link_libraries(Demo PRIVATE Qt${QT_VERSION_MAJOR}::Widgets)
```

把实际使用的 .ui、含 Q_OBJECT 的头和 .qrc 列进目标源文件。Ninja + MSVC 请从对应的开发者终端执行。

```powershell
cmake -S . -B out/debug -G Ninja -DCMAKE_BUILD_TYPE=Debug "-DCMAKE_PREFIX_PATH=$env:QTDIR" -DCMAKE_EXPORT_COMPILE_COMMANDS=ON
cmake --build out/debug --target Demo
ctest --test-dir out/debug --output-on-failure
```

Visual Studio 是多配置生成器。同一构建目录可以分别构建 Debug 与 Release。

```powershell
cmake -S . -B out/vs -G "Visual Studio 17 2022" -A x64 "-DCMAKE_PREFIX_PATH=$env:QTDIR"
cmake --build out/vs --config Release --target Demo
ctest --test-dir out/vs -C Release --output-on-failure
```

共享预设写入 CMakePresets.json。下面示例需要 CMake 3.21+、Ninja 和已设置的 QTDIR。

```json
{
  "version": 3,
  "configurePresets": [{
    "name": "dev", "generator": "Ninja",
    "binaryDir": "${sourceDir}/out/${presetName}",
    "cacheVariables": {
      "CMAKE_BUILD_TYPE": "Debug",
      "CMAKE_PREFIX_PATH": "$env{QTDIR}",
      "CMAKE_EXPORT_COMPILE_COMMANDS": "ON"
    }
  }],
  "buildPresets": [{ "name": "dev-build", "configurePreset": "dev" }]
}
```

`cmake --list-presets=all` 查看预设。先 `cmake --preset dev`，再 `cmake --build --preset dev-build`。
配置预设和构建预设可以不同名。用 `:QtBuildPreset` 查看助手入口。
`:QtGenerateCMakePresets` 可辅助生成，已有预设时先检查差异。`:QtRestore` 用于重新配置 CMake。
个人参数放入 CMakeUserPresets.json，继承共享预设并为个人配置使用独立 binaryDir。

## ps1 PowerShell 构建脚本

先阅读 param、调用的子脚本、清理范围、安装目录和退出码。`:QtScripts` 列出项目 scripts/ 下的文件及内置脚本。
tools/ 下的脚本可从项目根目录用终端调用，助手不会自动扫描该目录。不要假定所有脚本都有 -Clean、-Install 或 -WhatIf。

```powershell
Get-Command powershell, pwsh, xmake, cmake -ErrorAction SilentlyContinue
Get-Help .\tools\build.ps1 -Full
powershell.exe -NoProfile -ExecutionPolicy RemoteSigned -File .\tools\build.ps1 -Mode release
```

powershell.exe 通常指 Windows PowerShell 5.1，pwsh 指新版 PowerShell。按项目要求选用。
RemoteSigned 只作用于本次进程，组织策略仍然有效。先检查脚本来源和签名。
如果 5.1 脚本包含中文，保存为 UTF-8 with BOM。带空格的路径用引号，参数分开传递。

**示例 tools/build.ps1**。适用于上面的 CMake + Ninja 工程。首次或手动指定 -Configure 时配置。

```powershell
[CmdletBinding()]
param(
    [ValidateSet('debug','release')][string]$Mode = 'release',
    [switch]$Configure
)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$out = Join-Path $root "out/$Mode"
if ($Configure -or !(Test-Path "$out/CMakeCache.txt")) {
    if (!$env:QTDIR) { throw 'Set QTDIR first' }
    $type = if ($Mode -eq 'debug') { 'Debug' } else { 'Release' }
    & cmake -S $root -B $out -G Ninja "-DCMAKE_BUILD_TYPE=$type" "-DCMAKE_PREFIX_PATH=$env:QTDIR"
    if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
}
& cmake --build $out --target Demo
exit $LASTEXITCODE
```

编辑器任务把程序设为 powershell.exe，将 -NoProfile、-File、脚本路径和每个参数作为独立项传递。
VSCode 中 launch.json 的 preLaunchTask 要与 tasks.json 的 label 一致。Neovim 可用 vim.system 参数数组执行同一命令。
只有退出码为 0 才启动调试器。不要在共享脚本里写个人 SDK 绝对路径。

## versions 多版本并存和发布

先确定切换的是哪一项。Qt 版本、编译器、CPU 架构、优化模式、业务后端和产品版本各有独立用途。

| 场景 | 推荐做法 | 如何验证 |
|---|---|---|
| Qt 5 和 Qt 6 | 分别指定 Qt 根目录，分开缓存与输出 | 检查 qmake 路径及版本 |
| MSVC 和 MinGW | 选择匹配的 Qt 二进制和第三方库 | 查看编译器和链接命令 |
| x64 和 x86 | 分开构建目录并匹配 DLL 位数 | 核对 CMake 的 -A 或 Xmake 的 -a |
| Debug 和 Release | 分开对象文件及运行目录 | 核对 EXE、PDB 和调试版 Qt DLL |
| 不同算法后端 | 先查项目选项和目标依赖 | 查看构建日志中的目标名称 |
| 多个发行版本 | 用项目版本文件或发布标签标识，按版本分开存放产物 | 核对版本、架构和部署清单 |

**CMake 并存示例**。假设 QT5_ROOT 和 QT6_ROOT 已分别指向对应 kit，使用相同架构和兼容的编译器。

```powershell
& "$env:QT5_ROOT/bin/qmake.exe" -query QT_VERSION
& "$env:QT6_ROOT/bin/qmake.exe" -query QT_VERSION
cmake -S . -B out/qt5-debug -G Ninja -DCMAKE_BUILD_TYPE=Debug "-DQT_DIR=$env:QT5_ROOT/lib/cmake/Qt5" "-DCMAKE_PREFIX_PATH=$env:QT5_ROOT"
cmake --build out/qt5-debug
cmake -S . -B out/qt6-release -G Ninja -DCMAKE_BUILD_TYPE=Release "-DQT_DIR=$env:QT6_ROOT/lib/cmake/Qt6" "-DCMAKE_PREFIX_PATH=$env:QT6_ROOT"
cmake --build out/qt6-release
```

以上 QT_DIR 对应前文 `find_package(QT NAMES ...)`。直接调用 find_package(Qt6 ...) 时用 Qt6_DIR。
每次切换后检查 CMakeCache.txt 中实际命中的 Qt5_DIR 或 Qt6_DIR。安装目录或生成器发生变化时优先新建构建目录。

**Xmake 顺序切换示例**。工程需同时支持两个 Qt 版本，并使用 $(builddir) 组织输出。

```powershell
xmake f -m debug -a x64 -o out/qt5-debug "--qt=$env:QT5_ROOT"
xmake build Demo
xmake f -m release -a x64 -o out/qt6-release "--qt=$env:QT6_ROOT"
xmake build Demo
```

-o 分开产物，项目的活动配置仍会变化。回到上一套前重新选择配置。需要并行构建时使用独立工作目录，避免共享 .xmake 和部署目录。
切换 Qt 后还要核对 windeployqt 来源。发布目录内不要混放不同 Qt 主版本的 plugins、platforms 和 DLL。

**DC_Touch 项目示例**。在仓库根目录运行。其他项目按自身脚本调整。

```powershell
.\tools\build_vision.ps1 -ConfigureOnly
.\tools\build_vision.ps1                  # 默认 HALCON Release
.\tools\build_vision.ps1 -Mode debug
.\tools\build_vision.ps1 -Vision both     # 双后端构建，尚未安装
.\tools\build_vision.ps1 -PrintProgram    # 查询开发版程序路径
```

开发输出在 build/app/bin，Debug 和 Release 共用当前 EXE。双后端输出在 build/both/bin，DC_Touch.exe 是启动器。
调试算法进程时选择实际的 DC_Touch_HALCON.exe 或 DC_Touch_OCV.exe。发布前先看 docs/editor-build.md 和 tools/release.ps1。
正式发布脚本包含检查、测试和安装，可能替换已有部署产物。兼容旧系统需要在目标系统验证运行库和实际启动。

## debug 调试、测试与运行目录

1. 终端确认构建成功，找到实际生成的程序。多配置生成器可能追加 Debug 或 Release 子目录。
2. 确认 cwd。程序用相对路径读取配置、配方或插件时，保持与正常运行一致。
3. Windows 检查目标目录、PATH、Qt bin 和 platforms/qwindows.dll。调试版可能需要 qwindowsd.dll。
4. Neovim 用 `:verbose nmap <F5>` 检查绑定。使用 nvim-dap 时核对适配器、program、cwd、env 和符号文件。
5. VSCode 检查 .vscode/launch.json 的 program、cwd、preLaunchTask。附加到进程时确认选中实际主程序。
6. CMake 可用 `:QtTest` 运行 CTest。Xmake 项目优先使用已注册测试或仓库测试脚本。

DC_Touch 需启用并信任 .nvim.lua。`:DcxBuild debug` 可独立构建。F5 需要 nvim-dap 和 CodeLLDB。
从终端启动 Neovim 前先设置 QTDIR。需要核对实际环境时执行 `:echo $QTDIR` 和 `:echo exepath('xmake')`。

## faq 常见故障排查

| 症状 | 先查什么 |
|---|---|
| QtGuide 不存在 | 重启 Neovim，查看 :messages，确认 Qt 助手配置已加载 |
| 项目设置不生效 | :pwd、:set exrc?、:messages，检查根目录与文件信任状态 |
| 选了 Qt 6 仍链接 Qt 5 | 检查 PATH、CMakeCache.txt、Xmake 当前配置和导入库目录 |
| 无改动仍编译大量 cpp | 对比两次编译命令中的宏、时间戳、包含路径和公共头文件 |
| 只出现 qrc 和链接 | 核对资源清单、生成依赖中的中文路径、资源时间戳 |
| 只显示复制或部署 | 比较 EXE 与对象文件时间，检查 after_build 和部署脚本 |
| DLL 被占用 | 查找使用它的程序和并行部署任务，确认关闭后再部署 |
| 修改代码后运行旧版本 | 对照目标、后端、模式、输出路径及启动器的子进程 |
| 编辑器报错但终端通过 | 比较 cwd、PATH、工具链和 compile_commands.json，检查 :QtLsp |
| 找不到脚本 | 检查 scripts/ 与 tools/，执行 Get-Command 和 Test-Path |
| 切换版本后断点灰色 | 检查运行的 EXE 与 PDB 是否来自同一次构建，确认优化设置 |

提交问题时记录实际执行命令、第一条错误、活动模式和工具版本。分享前移除密钥及个人路径。
