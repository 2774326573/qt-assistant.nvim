-- Xmake 中文 API 文档：add_* 配置、编译标志、依赖、路径与包定义接口
return {
  add_addons = {
    sig = "add_addons(name: string, ...) → nil",
    desc = "声明当前项目使用的内置或第三方扩展插件（addon）。",
    params = {
      "name  string  扩展名，可一次传入多个。",
    },
    example = 'add_addons("xmake-addon-demo")',
    notes = {
      "用于在全局作用域启用自定义扩展规则或工具集成。",
    },
  },
  add_aicpuflags = {
    sig = "add_aicpuflags(flag: string, ..., opt?: table) → nil",
    desc = "添加昇腾 AI CPU 编译器（aicpu）的编译选项。",
    params = {
      "flag  string  编译器标志，可传入多个。",
      "opt   table?  可选 {force = true, tools = ...}。",
    },
    example = 'add_aicpuflags("-O2", {force = true})',
    notes = {
      "用于华为 Ascend 工具链场景；force = true 可跳过自动检测直接透传。",
    },
  },
  add_arflags = {
    sig = "add_arflags(flag: string, ..., opt?: table) → nil",
    desc = "添加静态库归档器（ar / lib.exe）选项。",
    params = {
      "flag  string  归档选项，可传入多个。",
      "opt   table?  可选 {force = true, tools = ...}。",
    },
    example = 'add_arflags("-static", {force = true})',
    notes = {
      "仅在构建静态库（static）归档阶段生效。",
    },
  },
  add_ascflags = {
    sig = "add_ascflags(flag: string, ..., opt?: table) → nil",
    desc = "添加昇腾 Ascend C 编译器选项。",
    params = {
      "flag  string  Ascend C 编译标志。",
      "opt   table?  可选 {force = true, tools = ...}。",
    },
    example = 'add_ascflags("-O2", {force = true})',
    notes = {
      "用于华为昇腾 Ascend C 算子编译。",
    },
  },
  add_ascnpuarchs = {
    sig = "add_ascnpuarchs(arch: string, ...) → nil",
    desc = "指定昇腾 NPU 目标架构列表。",
    params = {
      "arch  string  NPU 架构型号，如 ascend910b。",
    },
    example = 'add_ascnpuarchs("ascend910b")',
    notes = {
      "配合 Ascend C 规则决定生成的 NPU 算子架构。",
    },
  },
  add_asflags = {
    sig = "add_asflags(flag: string, ..., opt?: table) → nil",
    desc = "添加汇编器（as / nasm / ml）选项。",
    params = {
      "flag  string  汇编编译标志，可传入多个。",
      "opt   table?  可选 {force = true, tools = ...}。",
    },
    example = 'add_asflags("-f elf64", {force = true})',
    notes = {
      "默认会检测编译器是否支持该标志，传 force = true 可强制传递。",
    },
  },
  add_bindirs = {
    sig = "add_bindirs(dir: string, ...) → nil",
    desc = "在 package 中登记可执行文件或动态库目录。",
    params = {
      "dir  string  相对于包安装根目录的子目录，如 bin。",
    },
    example = 'package("mytool")\n    add_bindirs("bin")\npackage_end()',
    notes = {
      "添加后 Xmake 会将该目录纳入运行时 PATH/环境搜索路径。",
    },
  },
  add_cflags = {
    sig = "add_cflags(flag: string, ..., opt?: table) → nil",
    desc = "仅向 C 编译器传递编译选项（不影响 C++）。",
    params = {
      "flag  string  C 编译选项，可传入多个。",
      "opt   table?  可选 {force = true, tools = ..., public = true}。",
    },
    example = 'add_cflags("-Wall", "-Werror", {tools = "gcc"})',
    notes = {
      "若需同时作用于 C 和 C++，请改用 add_cxflags。",
    },
  },
  add_cfuncs = {
    sig = "add_cfuncs(func: string, ...) → nil",
    desc = "在 option 中声明需要检测的 C 库函数。",
    params = {
      "func  string  函数名，可一次传入多个。",
    },
    example = 'option("posix")\n    add_cincludes("unistd.h")\n    add_cfuncs("fork", "pipe")\noption_end()',
    notes = {
      "全部检测通过时该 option 才会自动启用。",
    },
  },
  add_cincludes = {
    sig = "add_cincludes(header: string, ...) → nil",
    desc = "在 option 中声明需要检测是否存在的 C 头文件。",
    params = {
      "header  string  头文件名，如 pthread.h。",
    },
    example = 'option("pthread")\n    add_cincludes("pthread.h")\noption_end()',
    notes = {
      "可配合 add_cfuncs / add_links 完成自动特性探测。",
    },
  },
  add_cleanfiles = {
    sig = "add_cleanfiles(path: string, ...) → nil",
    desc = "登记执行 xmake clean 时需要额外清理的文件或目录。",
    params = {
      "path  string  文件路径或通配模式，支持 $(builddir) 变量。",
    },
    example = 'add_cleanfiles("$(builddir)/generated/**")',
    notes = {
      "适合清理自定义脚本生成的中间产物或缓存目录。",
    },
  },
  add_components = {
    sig = "add_components(name: string, ..., opt?: table) → nil",
    desc = "在 package 中声明可选组件，供依赖方按需启用。",
    params = {
      "name  string  组件名称，可传入多个。",
      "opt   table?  可选 {deps = ...} 指定组件间依赖。",
    },
    example = 'package("qt6")\n    add_components("core", "widgets")\npackage_end()',
    notes = {
      "配合 on_component 回调为每个组件配置独立的链接库与宏定义。",
    },
  },
  add_configfiles = {
    sig = "add_configfiles(file: string, ..., opt?: table) → nil",
    desc = "注册配置文件模板（如 config.h.in），构建前自动替换变量并生成输出。",
    params = {
      "file  string  模板路径，支持通配符。",
      "opt   table?  可选 {filename = ..., prefixdir = ..., variables = ...}。",
    },
    example = 'set_configdir("$(builddir)/generated")\nadd_configfiles("config.h.in")\nadd_includedirs("$(builddir)/generated")',
    notes = {
      "常与 set_configvar、set_configdir 配合，生成后记得把输出目录加入 add_includedirs。",
    },
  },
  add_configs = {
    sig = "add_configs(name: string, opt: table) → nil",
    desc = "在 package 中声明包级配置项（如 shared、pic、功能开关）。",
    params = {
      "name  string  配置项名称。",
      "opt   table   {description, default, type, values, readonly}。",
    },
    example = 'add_configs("tls", {description = "Enable TLS", default = true, type = "boolean"})',
    notes = {
      "用户可在 add_requires(\"pkg\", {configs = {tls = false}}) 中覆盖。",
    },
  },
  add_csflags = {
    sig = "add_csflags(flag: string, ..., opt?: table) → nil",
    desc = "添加 C# 编译器选项。",
    params = {
      "flag  string  C# 编译标志。",
      "opt   table?  可选 {force = true, tools = ...}。",
    },
    example = 'add_csflags("-optimize+", {force = true})',
    notes = {
      "仅在构建 C# 目标时生效。",
    },
  },
  add_csnippets = {
    sig = "add_csnippets(name: string, code: string, opt?: table) → nil",
    desc = "在 option 中通过编译一段 C 代码片段来检测编译器/库特性。",
    params = {
      "name  string  检测项名称。",
      "code  string  待试编译的 C 代码片段。",
      "opt   table?  可选 {tryrun = true, output = true}。",
    },
    example = 'add_csnippets("has_atomic", "int main() { return __atomic_always_lock_free(4, 0); }")',
    notes = {
      "适合 add_cfuncs 无法覆盖的语法、内建宏或运行结果探测。",
    },
  },
  add_ctypes = {
    sig = "add_ctypes(typename: string, ...) → nil",
    desc = "在 option 中检测指定的 C 类型是否存在。",
    params = {
      "typename  string  类型名，如 wchar_t、ssize_t。",
    },
    example = 'option("wchar")\n    add_cincludes("wchar.h")\n    add_ctypes("wchar_t")\noption_end()',
    notes = {
      "检测前通常需用 add_cincludes 指定对应头文件。",
    },
  },
  add_cuflags = {
    sig = "add_cuflags(flag: string, ..., opt?: table) → nil",
    desc = "添加 CUDA 编译器（nvcc / clang）选项。",
    params = {
      "flag  string  CUDA 编译选项。",
      "opt   table?  可选 {force = true, tools = ...}。",
    },
    example = 'add_cuflags("-lineinfo", "--use_fast_math")',
    notes = {
      "仅作用于 .cu 源文件编译阶段。",
    },
  },
  add_cugencodes = {
    sig = "add_cugencodes(arch: string, ...) → nil",
    desc = "设置 CUDA GPU 架构代码生成选项（-gencode）。",
    params = {
      "arch  string  如 native、sm_80、compute_80。",
    },
    example = 'add_cugencodes("native")\nadd_cugencodes("sm_75", "sm_86")',
    notes = {
      '传 "native" 会自动探测本机显卡算力架构。',
    },
  },
  add_culdflags = {
    sig = "add_culdflags(flag: string, ..., opt?: table) → nil",
    desc = "添加 CUDA 设备代码链接（dlink）阶段选项。",
    params = {
      "flag  string  CUDA 设备链接标志。",
      "opt   table?  可选 {force = true}。",
    },
    example = 'add_culdflags("-rdc=true", {force = true})',
    notes = {
      "仅在启用 CUDA 分离编译与设备链接时使用。",
    },
  },
  add_cxflags = {
    sig = "add_cxflags(flag: string, ..., opt?: table) → nil",
    desc = "同时向 C 和 C++ 编译器传递选项，可按工具链过滤。",
    params = {
      "flag  string  编译标志，可传入多个。",
      "opt   table?  可选 {tools = ..., force = true, public = true}。",
    },
    example = 'add_cxflags("/utf-8", {tools = "cl"})\nadd_cxflags("-Wall", {tools = {"gcc", "clang"}})',
    notes = {
      "默认会检测标志有效性并自动忽略不支持的选项；force = true 可强制传递。",
    },
  },
  add_cxxflags = {
    sig = "add_cxxflags(flag: string, ..., opt?: table) → nil",
    desc = "仅向 C++ 编译器传递编译选项（不影响 C）。",
    params = {
      "flag  string  C++ 编译选项，可传入多个。",
      "opt   table?  可选 {tools = ..., force = true, public = true}。",
    },
    example = 'add_cxxflags("-Wall", "-Wextra", {tools = "gxx"})',
    notes = {
      "若需同时用于 C 与 C++，请使用 add_cxflags。",
    },
  },
  add_cxxfuncs = {
    sig = "add_cxxfuncs(func: string, ...) → nil",
    desc = "在 option 中声明需要检测的 C++ 函数或符号。",
    params = {
      "func  string  C++ 函数名（可带命名空间）。",
    },
    example = 'option("std_fs")\n    add_cxxincludes("filesystem")\n    add_cxxfuncs("std::filesystem::exists")\noption_end()',
    notes = {
      "需配合 add_cxxincludes 和 set_languages 指定头文件与标准。",
    },
  },
  add_cxxincludes = {
    sig = "add_cxxincludes(header: string, ...) → nil",
    desc = "在 option 中检测指定的 C++ 头文件是否可用。",
    params = {
      "header  string  C++ 头文件名，如 span、optional。",
    },
    example = 'option("span")\n    set_languages("cxx20")\n    add_cxxincludes("span")\noption_end()',
    notes = {
      "所有声明的头文件都存在时选项才会启用。",
    },
  },
  add_cxxsnippets = {
    sig = "add_cxxsnippets(name: string, code: string, opt?: table) → nil",
    desc = "在 option 中通过试编译 C++ 代码片段检测语言或库特性。",
    params = {
      "name  string  检测项名称。",
      "code  string  待试编译的 C++ 代码片段。",
      "opt   table?  可选 {configs = {languages = ...}, tryrun = true}。",
    },
    example = 'add_cxxsnippets("concepts", "template<typename T> concept Int = std::is_integral_v<T>;")',
    notes = {
      "适合检测模板、concepts、constexpr 等 C++ 特性支持。",
    },
  },
  add_cxxtypes = {
    sig = "add_cxxtypes(typename: string, ...) → nil",
    desc = "在 option 中检测指定的 C++ 类型是否存在。",
    params = {
      "typename  string  类型名，如 std::string_view。",
    },
    example = 'option("sv")\n    add_cxxincludes("string_view")\n    add_cxxtypes("std::string_view")\noption_end()',
    notes = {
      "常与 add_cxxincludes 组合使用。",
    },
  },
  add_dcflags = {
    sig = "add_dcflags(flag: string, ..., opt?: table) → nil",
    desc = "添加 D 语言编译器（dmd / ldc2 / gdc）选项。",
    params = {
      "flag  string  D 编译标志。",
      "opt   table?  可选 {force = true, tools = ...}。",
    },
    example = 'add_dcflags("-release", "-boundscheck=off")',
    notes = {
      "仅在构建 D 语言目标时生效。",
    },
  },
  add_defines = {
    sig = "add_defines(macro: string, ..., opt?: table) → nil",
    desc = "添加预处理宏定义（无需写 -D / /D 前缀）。",
    params = {
      "macro  string  宏名或 KEY=VALUE 形式。",
      "opt    table?  可选 {public = true, interface = true}。",
    },
    example = 'add_defines("USE_CAMERA=1")\nadd_defines("APP_API=__declspec(dllexport)", {public = false})',
    notes = {
      "频繁变动的目标级宏会导致增量缓存失效，建议用 add_configfiles 生成配置头。",
    },
  },
  add_deps = {
    sig = "add_deps(name: string, ..., opt?: table) → nil",
    desc = "声明对项目内其他目标、选项、规则或包的依赖关系。",
    params = {
      "name  string  被依赖的目标/选项/包名。",
      "opt   table?  可选 {inherit = false, public = true, order = true}。",
    },
    example = 'add_deps("common")\nadd_deps("codegen", {inherit = false})',
    notes = {
      "inherit = false 仅保留构建顺序，不继承对方的 public 头文件与链接库。",
    },
  },
  add_embeddirs = {
    sig = "add_embeddirs(dir: string, ..., opt?: table) → nil",
    desc = "添加 C23 #embed 指令的嵌入文件搜索目录。",
    params = {
      "dir  string  资源搜索目录，可传入多个。",
      "opt  table?  可选 {public = true}。",
    },
    example = 'add_embeddirs("assets/shaders")',
    notes = {
      "对应编译器 --embed-dir / -embed-dir 参数。",
    },
  },
  add_extrafiles = {
    sig = "add_extrafiles(file: string, ..., opt?: table) → nil",
    desc = "登记不参与编译但需在 IDE 工程中展示或打包的额外文件。",
    params = {
      "file  string  文件路径或通配符，如 docs/*.md。",
      "opt   table?  可选 {prefixdir = ...}。",
    },
    example = 'add_extrafiles("README.md", "config/*.json")',
    notes = {
      "生成 VS/Xcode/CMake 工程文件时会将这些文件一并收录展示。",
    },
  },
  add_extsources = {
    sig = "add_extsources(source: string, ...) → nil",
    desc = "在 package 中声明外部系统包来源（pkgconfig、brew、apt 等）。",
    params = {
      "source  string  外部源标识，如 pkgconfig::zlib、apt::zlib1g-dev。",
    },
    example = 'add_extsources("pkgconfig::zlib", "brew::zlib", "apt::zlib1g-dev")',
    notes = {
      "系统已安装对应库时可优先复用，避免从源码重复编译。",
    },
  },
  add_fcflags = {
    sig = "add_fcflags(flag: string, ..., opt?: table) → nil",
    desc = "添加 Fortran 编译器（gfortran / ifort）选项。",
    params = {
      "flag  string  Fortran 编译选项。",
      "opt   table?  可选 {force = true, tools = ...}。",
    },
    example = 'add_fcflags("-ffree-form", "-O2")',
    notes = {
      "仅作用于 Fortran 源文件编译阶段。",
    },
  },
  add_features = {
    sig = "add_features(feature: string, ...) → nil",
    desc = "在 option 中检测编译器支持的语言特性。",
    params = {
      "feature  string  特性名，如 c_static_assert、cxx_constexpr。",
    },
    example = 'option("constexpr")\n    add_features("cxx_constexpr")\noption_end()',
    notes = {
      "配合 option 自动判断当前工具链是否支持指定标准特性。",
    },
  },
  add_filegroups = {
    sig = "add_filegroups(name: string, opt: table) → nil",
    desc = "在生成 IDE 工程（VS/Xcode）时为源文件定义分组目录结构。",
    params = {
      "name  string  分组路径名称，如 Core/UI。",
      "opt   table   {rootdir = ..., files = ..., mode = 'tree'|'plain'}。",
    },
    example = 'add_filegroups("Core", {rootdir = "src/core", files = {"**.cpp", "**.h"}})',
    notes = {
      "仅影响 IDE 工程树显示，不改变实际编译行为。",
    },
  },
  add_files = {
    sig = "add_files(pattern: string, ..., opt?: table) → nil",
    desc = "向目标添加源文件，支持 * 单层匹配和 ** 递归匹配。",
    params = {
      "pattern  string  文件路径或通配符，可传入多个。",
      "opt      table?  可选文件级配置，如 {cxflags = ..., rules = ...}。",
    },
    example = 'add_files("src/**.cpp", "ui/*.ui")\nadd_files("src/simd.cpp", {cxflags = "-mavx2"})',
    notes = {
      "支持用 | 排除文件，或配合 remove_files 剔除不需要的匹配项。",
    },
  },
  add_forceincludes = {
    sig = "add_forceincludes(header: string, ..., opt?: table) → nil",
    desc = "强制所有源文件在编译前自动包含指定头文件（-include / /FI）。",
    params = {
      "header  string  头文件路径，可传入多个。",
      "opt     table?  可选 {public = true}。",
    },
    example = 'add_forceincludes("include/pch_defs.h")',
    notes = {
      "适合注入全局宏或兼容头；注意会增加所有源文件的重新编译依赖。",
    },
  },
  add_frameworkdirs = {
    sig = "add_frameworkdirs(dir: string, ..., opt?: table) → nil",
    desc = "添加框架（Framework）搜索目录（macOS/iOS 常用，对应 -F）。",
    params = {
      "dir  string  框架目录路径，可传入多个。",
      "opt  table?  可选 {public = true}。",
    },
    example = 'add_frameworkdirs("/Library/Frameworks")',
    notes = {
      "配合 add_frameworks 查找非系统默认位置的框架。",
    },
  },
  add_frameworks = {
    sig = "add_frameworks(name: string, ..., opt?: table) → nil",
    desc = "引入系统框架（macOS/iOS）或 Qt 模块（配合 qt.* 规则）。",
    params = {
      "name  string  框架或 Qt 模块名，如 QtWidgets、Cocoa。",
      "opt   table?  可选 {public = true}。",
    },
    example = 'add_rules("qt.widgetapp")\nadd_frameworks("QtWidgets", "QtNetwork")',
    notes = {
      "在 Qt 工程中用于启用对应 Qt 模块的头文件、MOC 与链接库。",
    },
  },
  add_gcflags = {
    sig = "add_gcflags(flag: string, ..., opt?: table) → nil",
    desc = "添加 Go 编译器选项。",
    params = {
      "flag  string  Go 编译标志。",
      "opt   table?  可选 {force = true}。",
    },
    example = 'add_gcflags("-N", "-l")',
    notes = {
      "仅在构建 Go 目标时生效。",
    },
  },
  add_headerfiles = {
    sig = "add_headerfiles(pattern: string, ..., opt?: table) → nil",
    desc = "登记目标的头文件，用于 IDE 工程展示与 xmake install 安装。",
    params = {
      "pattern  string  头文件路径，可用括号 () 指定保留的相对目录结构。",
      "opt      table?  可选 {prefixdir = ..., install = false}。",
    },
    example = 'add_headerfiles("include/(app/**.h)")',
    notes = {
      "此接口不设置编译器的头文件搜索路径，搜索目录需另用 add_includedirs。",
    },
  },
  add_imports = {
    sig = "add_imports(module: string, ...) → nil",
    desc = "在作用域内预先导入脚本模块，供回调中直接使用无需重复 import。",
    params = {
      "module  string  模块路径，如 core.project.config、lib.detect.find_tool。",
    },
    example = 'rule("demo")\n    add_imports("lib.detect.find_tool")\n    on_load(function(t) print(find_tool("cmake")) end)\nrule_end()',
    notes = {
      "导入的模块在当前作用域的各生命周期回调中均可直接访问。",
    },
  },
  add_includedirs = {
    sig = "add_includedirs(dir: string, ..., opt?: table) → nil",
    desc = "添加头文件搜索目录（-I / /I）。",
    params = {
      "dir  string  包含目录路径，可传入多个。",
      "opt  table?  可选 {public = true, interface = true}。",
    },
    example = 'add_includedirs("include", {public = true})\nadd_includedirs("src/internal")',
    notes = {
      "public = true 会传递给依赖当前目标的其他目标；第三方库头文件可用 add_sysincludedirs 抑制警告。",
    },
  },
  add_installfiles = {
    sig = "add_installfiles(pattern: string, ..., opt?: table) → nil",
    desc = "添加执行 xmake install 时需一并安装的文件或资源。",
    params = {
      "pattern  string  文件路径，支持用 () 保留相对子目录。",
      "opt      table?  可选 {prefixdir = 'share/app'} 指定安装子目录。",
    },
    example = 'add_installfiles("assets/(**.png)", {prefixdir = "share/demo"})',
    notes = {
      "安装路径相对于 set_installdir 或 xmake install -o 指定目录。",
    },
  },
  add_kcflags = {
    sig = "add_kcflags(flag: string, ..., opt?: table) → nil",
    desc = "添加 Kotlin Native 编译器选项。",
    params = {
      "flag  string  Kotlin 编译标志。",
      "opt   table?  可选 {force = true}。",
    },
    example = 'add_kcflags("-opt")',
    notes = {
      "仅在构建 Kotlin Native 目标时生效。",
    },
  },
  add_languages = {
    sig = "add_languages(lang: string, ...) → nil",
    desc = "向目标追加语言标准（与 set_languages 类似但采用追加语义）。",
    params = {
      "lang  string  语言标准，如 c11、cxx20、gnuxx17。",
    },
    example = 'add_languages("c11", "cxx20")',
    notes = {
      "适合在已有标准基础上追加另一门语言的标准版本。",
    },
  },
  add_ldflags = {
    sig = "add_ldflags(flag: string, ..., opt?: table) → nil",
    desc = "为可执行程序（binary）链接阶段添加链接器选项。",
    params = {
      "flag  string  链接器标志，可传入多个。",
      "opt   table?  可选 {tools = ..., force = true, public = true}。",
    },
    example = 'add_ldflags("/SUBSYSTEM:WINDOWS", {tools = "link", force = true})',
    notes = {
      "仅作用于可执行目标；动态库链接选项请用 add_shflags。",
    },
  },
  add_linkdirs = {
    sig = "add_linkdirs(dir: string, ..., opt?: table) → nil",
    desc = "添加链接器库文件搜索目录（-L / /LIBPATH）。",
    params = {
      "dir  string  库搜索目录路径，可传入多个。",
      "opt  table?  可选 {public = true}。",
    },
    example = 'add_linkdirs("vendor/lib/$(plat)/$(arch)")',
    notes = {
      "配合 add_links 查找预编译静态库或导入库。",
    },
  },
  add_linkgroups = {
    sig = "add_linkgroups(lib: string, ..., opt?: table) → nil",
    desc = "定义链接库分组，控制 --start-group/--end-group、whole-archive 或静态链接。",
    params = {
      "lib  string  库名称，可传入多个。",
      "opt  table?  可选 {name = ..., group = true, whole = true, static = true}。",
    },
    example = 'add_linkgroups("a", "b", {whole = true, group = true})',
    notes = {
      "用于解决静态库循环依赖或强制保留未直接引用的全局注册对象。",
    },
  },
  add_linkorders = {
    sig = "add_linkorders(first: string, second: string, ...) → nil",
    desc = "声明库文件之间的相对链接顺序（前者排在后者之前）。",
    params = {
      "first   string  排在前面的库名或 linkgroup 名。",
      "second  string  排在后面的库名，可继续列出更多。",
    },
    example = 'add_linkorders("app_core", "plugin_base", "zlib")',
    notes = {
      "在静态链接对库顺序敏感的平台（如 Linux GNU ld）尤为重要。",
    },
  },
  add_links = {
    sig = "add_links(lib: string, ..., opt?: table) → nil",
    desc = "按名称链接外部库（无需写 lib 前缀或 .lib/.a/.so 后缀）。",
    params = {
      "lib  string  库名，可传入多个。",
      "opt  table?  可选 {public = true, interface = true}。",
    },
    example = 'add_linkdirs("vendor/lib")\nadd_links("foo", "bar")',
    notes = {
      "仅传递链接参数，不负责下载包或声明内部目标构建顺序（分别用 add_packages / add_deps）。",
    },
  },
  add_mflags = {
    sig = "add_mflags(flag: string, ..., opt?: table) → nil",
    desc = "仅向 Objective-C（.m）编译器传递编译选项。",
    params = {
      "flag  string  Objective-C 编译标志。",
      "opt   table?  可选 {force = true, tools = ...}。",
    },
    example = 'add_mflags("-fobjc-arc")',
    notes = {
      "若需同时作用于 Objective-C 和 Objective-C++，请用 add_mxflags。",
    },
  },
  add_moduledirs = {
    sig = "add_moduledirs(dir: string, ...) → nil",
    desc = "添加自定义脚本模块的搜索目录，供 import() 加载。",
    params = {
      "dir  string  模块根目录路径，支持相对项目根目录。",
    },
    example = 'add_moduledirs("scripts/modules")',
    notes = {
      "之后在回调中可通过 import(\"my_helper\") 加载 scripts/modules/my_helper.lua。",
    },
  },
  add_mrcflags = {
    sig = "add_mrcflags(flag: string, ..., opt?: table) → nil",
    desc = "添加 macOS/Windows 资源编译器相关选项（mrc）。",
    params = {
      "flag  string  资源编译选项。",
      "opt   table?  可选 {force = true}。",
    },
    example = 'add_mrcflags("-O2", {force = true})',
    notes = {
      "一般用于特定资源编译规则扩展。",
    },
  },
  add_mxflags = {
    sig = "add_mxflags(flag: string, ..., opt?: table) → nil",
    desc = "同时向 Objective-C（.m）和 Objective-C++（.mm）编译器传递选项。",
    params = {
      "flag  string  编译标志，可传入多个。",
      "opt   table?  可选 {force = true, tools = ...}。",
    },
    example = 'add_mxflags("-fobjc-arc", "-Wall")',
    notes = {
      "类似 add_cxflags，作用于所有 Objective-C 系列源文件。",
    },
  },
  add_mxxflags = {
    sig = "add_mxxflags(flag: string, ..., opt?: table) → nil",
    desc = "仅向 Objective-C++（.mm）编译器传递编译选项。",
    params = {
      "flag  string  Objective-C++ 编译标志。",
      "opt   table?  可选 {force = true, tools = ...}。",
    },
    example = 'add_mxxflags("-fobjc-arc", "-std=c++20")',
    notes = {
      "仅作用于 .mm 文件编译。",
    },
  },
  add_ncflags = {
    sig = "add_ncflags(flag: string, ..., opt?: table) → nil",
    desc = "添加 Nim 编译器选项。",
    params = {
      "flag  string  Nim 编译标志。",
      "opt   table?  可选 {force = true}。",
    },
    example = 'add_ncflags("-d:release")',
    notes = {
      "仅在构建 Nim 目标时生效。",
    },
  },
  add_options = {
    sig = "add_options(name: string, ...) → nil",
    desc = "将已定义的 option 绑定到当前目标（启用时继承其宏、标志和依赖）。",
    params = {
      "name  string  选项名，可一次绑定多个。",
    },
    example = 'target("app")\n    add_options("logging", "simd")\ntarget_end()',
    notes = {
      "未绑定到目标的 option 不会自动把其 defines/links 应用到该目标。",
    },
  },
  add_orders = {
    sig = "add_orders(rule1: string, rule2: string, ...) → nil",
    desc = "在自定义 rule 中声明规则之间的执行先后顺序。",
    params = {
      "rule1  string  先执行的规则名。",
      "rule2  string  后执行的规则名。",
    },
    example = 'rule("my.codegen")\n    add_orders("my.codegen", "c++.build")\nrule_end()',
    notes = {
      "确保代码生成等前置规则在编译规则之前执行。",
    },
  },
  add_packagedirs = {
    sig = "add_packagedirs(dir: string, ...) → nil",
    desc = "添加本地预编译 .pkg 包目录的搜索路径。",
    params = {
      "dir  string  存放 *.pkg 目录的父目录路径。",
    },
    example = 'add_packagedirs("third_party/packages")',
    notes = {
      "适合离线或项目内嵌预编译依赖包。",
    },
  },
  add_packages = {
    sig = "add_packages(name: string, ..., opt?: table) → nil",
    desc = "将 add_requires 声明的远程/本地依赖包应用到当前目标。",
    params = {
      "name  string  包名（或 alias），可传入多个。",
      "opt   table?  可选 {public = true, components = {...}}。",
    },
    example = 'add_requires("zlib", "fmt")\ntarget("app")\n    add_packages("zlib", "fmt")\ntarget_end()',
    notes = {
      "会自动注入该包的头文件路径、库目录、链接库与宏定义。",
    },
  },
  add_patches = {
    sig = "add_patches(version: string, url: string, sha256?: string) → nil",
    desc = "在 package 中为指定版本添加源码补丁（.patch / .diff）。",
    params = {
      "version  string   版本号或匹配范围（如 '1.2.x'、'>=1.0'）。",
      "url      string   补丁下载地址或本地路径。",
      "sha256   string?  补丁文件 SHA256 校验值。",
    },
    example = 'add_patches("1.2.0", "patches/fix-msvc.patch", "e3b0c442...")',
    notes = {
      "解压源码后、执行 on_install 前自动应用补丁。",
    },
  },
  add_pcflags = {
    sig = "add_pcflags(flag: string, ..., opt?: table) → nil",
    desc = "添加 Pascal（fpc）编译器选项。",
    params = {
      "flag  string  Pascal 编译标志。",
      "opt   table?  可选 {force = true}。",
    },
    example = 'add_pcflags("-O2")',
    notes = {
      "仅在构建 Pascal 目标时生效。",
    },
  },
  add_platformdirs = {
    sig = "add_platformdirs(dir: string, ...) → nil",
    desc = "添加自定义平台定义目录。",
    params = {
      "dir  string  自定义平台脚本目录路径。",
    },
    example = 'add_platformdirs("platforms")',
    notes = {
      "用于扩展 Xmake 内置平台以外的自定义目标平台。",
    },
  },
  add_plugindirs = {
    sig = "add_plugindirs(dir: string, ...) → nil",
    desc = "添加项目级自定义插件（task）的搜索目录。",
    params = {
      "dir  string  插件目录路径。",
    },
    example = 'add_plugindirs("plugins")',
    notes = {
      "可把项目专用的 xmake 子命令插件随仓库一起分发。",
    },
  },
  add_rcflags = {
    sig = "add_rcflags(flag: string, ..., opt?: table) → nil",
    desc = "添加 Rust 编译器（rustc）选项。",
    params = {
      "flag  string  rustc 编译标志。",
      "opt   table?  可选 {force = true}。",
    },
    example = 'add_rcflags("-C opt-level=3")',
    notes = {
      "仅在构建 Rust 目标时生效。",
    },
  },
  add_repositories = {
    sig = "add_repositories(repo: string, opt?: table) → nil",
    desc = "添加自定义包仓库（Git URL 或本地仓库路径）。",
    params = {
      "repo  string  格式 'name url [branch]' 或本地目录路径。",
      "opt   table?  可选 {rootdir = ...}。",
    },
    example = 'add_repositories("my-repo https://github.com/org/xmake-repo.git main")',
    notes = {
      "之后可在 add_requires(\"my-repo::pkg\") 中指定从该仓库拉取。",
    },
  },
  add_requireconfs = {
    sig = "add_requireconfs(pattern: string, opt: table) → nil",
    desc = "批量覆盖或重写依赖包及其传递依赖的配置与版本。",
    params = {
      "pattern  string  包名或匹配模式，如 '*'、'libpng.*'、'**.zlib'。",
      "opt      table   {version, configs, override, system, debug}。",
    },
    example = 'add_requireconfs("*", {configs = {shared = true}})\nadd_requireconfs("libpng.zlib", {version = "1.3.1", override = true})',
    notes = {
      "非常适合统一整棵依赖树的动态/静态库选项或固定子依赖版本。",
    },
  },
  add_requires = {
    sig = "add_requires(pkg: string, ..., opt?: table) → nil",
    desc = "在全局作用域声明外部依赖包及版本约束，配置阶段自动拉取构建。",
    params = {
      "pkg  string  包名及可选版本，如 'zlib 1.3.x'、'vcpkg::fmt'。",
      "opt  table?  可选 {optional, configs, alias, system, debug}。",
    },
    example = 'add_requires("zlib >=1.2.13", {configs = {shared = false}})\nadd_requires("fmt", {optional = true})',
    notes = {
      "声明后需在具体 target 内调用 add_packages() 才会生效。",
    },
  },
  add_resources = {
    sig = "add_resources(version: string, name: string, url: string, sha256?: string) → nil",
    desc = "在 package 中为指定版本附加额外资源文件或子包。",
    params = {
      "version  string   版本号或匹配范围。",
      "name     string   资源名称（回调中通过 package:resourcedir(name) 读取）。",
      "url      string   资源 URL 或路径。",
      "sha256   string?  校验值。",
    },
    example = 'add_resources("1.0", "testdata", "https://example.com/data.zip", "e3b0...")',
    notes = {
      "常用于下载源码包之外的辅助模型、脚本或预编译组件。",
    },
  },
  add_rpathdirs = {
    sig = "add_rpathdirs(dir: string, ..., opt?: table) → nil",
    desc = "为 ELF/Mach-O 产物添加运行时动态库搜索路径（RPATH）。",
    params = {
      "dir  string  路径，如 '$ORIGIN'、'@loader_path'、'@executable_path/../lib'。",
      "opt  table?  可选 {installonly = true, public = true}。",
    },
    example = 'add_rpathdirs("$ORIGIN", "$ORIGIN/../lib")',
    notes = {
      "Linux/macOS 部署同目录动态库时常用；Windows 不使用 RPATH。",
    },
  },
  add_rules = {
    sig = "add_rules(name: string, ..., opt?: table) → nil",
    desc = "向目标或全局应用内置规则或自定义规则（如 mode.debug、qt.widgetapp）。",
    params = {
      "name  string  规则名称，可传入多个。",
      "opt   table?  可选规则参数表，在规则回调中可通过 target:extraconf 读取。",
    },
    example = 'add_rules("mode.debug", "mode.release")\ntarget("app")\n    add_rules("qt.widgetapp")\ntarget_end()',
    notes = {
      "Qt 工程常用 qt.widgetapp / qt.quickapp / qt.console / qt.shared / qt.static。",
    },
  },
  add_runenvs = {
    sig = "add_runenvs(name: string, value: string, ...) → nil",
    desc = "为 xmake run 追加运行时环境变量（与已有值按路径分隔符拼接）。",
    params = {
      "name   string  环境变量名，如 PATH、QT_PLUGIN_PATH。",
      "value  string  要追加的值，可传入多个。",
    },
    example = 'add_runenvs("PATH", "third_party/bin")\nadd_runenvs("QT_PLUGIN_PATH", "plugins")',
    notes = {
      "若希望覆盖而非追加，请改用 set_runenv。",
    },
  },
  add_scflags = {
    sig = "add_scflags(flag: string, ..., opt?: table) → nil",
    desc = "添加 Swift 编译器（swiftc）选项。",
    params = {
      "flag  string  Swift 编译标志。",
      "opt   table?  可选 {force = true}。",
    },
    example = 'add_scflags("-O", "-whole-module-optimization")',
    notes = {
      "仅在构建 Swift 目标时生效。",
    },
  },
  add_schemes = {
    sig = "add_schemes(name: string, ...) → nil",
    desc = "在 package 中声明多套构建/安装方案（scheme），支持按条件回退切换。",
    params = {
      "name  string  方案名，如 prebuilt、source。",
    },
    example = 'add_schemes("prebuilt", "source")',
    notes = {
      "配合 package:current_scheme() 在 on_fetch/on_install 中区分逻辑。",
    },
  },
  add_shflags = {
    sig = "add_shflags(flag: string, ..., opt?: table) → nil",
    desc = "为动态库（shared）链接阶段添加链接器选项。",
    params = {
      "flag  string  动态库链接标志，可传入多个。",
      "opt   table?  可选 {tools = ..., force = true, public = true}。",
    },
    example = 'add_shflags("-Wl,--no-undefined", {force = true})',
    notes = {
      "仅作用于 shared 目标；可执行程序请用 add_ldflags。",
    },
  },
  add_subdirs = {
    sig = "add_subdirs(dir: string, ...) → nil",
    desc = "加载子目录中的 xmake.lua（已废弃，建议改用 includes）。",
    params = {
      "dir  string  子目录路径或通配符。",
    },
    example = 'includes("src/*") -- 推荐替代 add_subdirs("src/*")',
    notes = {
      "保留用于兼容旧工程；新项目请统一使用 includes()。",
    },
  },
  add_subfiles = {
    sig = "add_subfiles(file: string, ...) → nil",
    desc = "加载子配置文件（已废弃，建议改用 includes）。",
    params = {
      "file  string  子脚本路径或通配符。",
    },
    example = 'includes("mk/*.lua") -- 推荐替代 add_subfiles("mk/*.lua")',
    notes = {
      "保留用于兼容旧工程；新项目请统一使用 includes()。",
    },
  },
  add_sysincludedirs = {
    sig = "add_sysincludedirs(dir: string, ..., opt?: table) → nil",
    desc = "添加系统级头文件搜索目录（-isystem / /external:I），屏蔽其中头文件警告。",
    params = {
      "dir  string  系统或第三方库头文件目录。",
      "opt  table?  可选 {public = true}。",
    },
    example = 'add_sysincludedirs("third_party/eigen/include", {public = true})',
    notes = {
      "开启 -Wall/-Werror 时，把第三方库放进 add_sysincludedirs 可避免大量外部警告。",
    },
  },
  add_syslinks = {
    sig = "add_syslinks(lib: string, ..., opt?: table) → nil",
    desc = "添加系统链接库（自动排在普通依赖库之后）。",
    params = {
      "lib  string  系统库名，如 pthread、dl、user32、ws2_32。",
      "opt  table?  可选 {public = true}。",
    },
    example = 'if is_plat("windows") then\n    add_syslinks("user32", "ws2_32")\nelseif is_plat("linux") then\n    add_syslinks("pthread", "dl")\nend',
    notes = {
      "放在普通库之后可满足静态链接时底层系统符号解析顺序。",
    },
  },
  add_tests = {
    sig = "add_tests(name: string, opt?: table) → nil",
    desc = "为当前目标注册测试用例，可通过 xmake test 运行。",
    params = {
      "name  string  测试用例名称。",
      "opt   table?  可选 {runargs, pass_outputs, fail_outputs, group, files}。",
    },
    example = 'add_tests("smoke", {runargs = {"--quick"}, pass_outputs = "OK"})',
    notes = {
      "运行 xmake test 或 xmake test target/smoke 可按组/名称筛选执行。",
    },
  },
  add_toolchaindirs = {
    sig = "add_toolchaindirs(dir: string, ...) → nil",
    desc = "添加自定义工具链定义目录。",
    params = {
      "dir  string  包含工具链脚本的目录路径。",
    },
    example = 'add_toolchaindirs("toolchains")',
    notes = {
      "适合项目维护自定义交叉编译工具链定义。",
    },
  },
  add_toolchains = {
    sig = "add_toolchains(name: string, ..., opt?: table) → nil",
    desc = "为目标或项目追加使用的工具链。",
    params = {
      "name  string  工具链名，如 clang、msvc、mingw、llvm。",
      "opt   table?  可选工具链参数，如 {plat = ..., arch = ...}。",
    },
    example = 'add_toolchains("clang")',
    notes = {
      "与 set_toolchains 类似，按追加语义合并工具链列表。",
    },
  },
  add_toolset = {
    sig = "add_toolset(kind: string, program: string, ...) → nil",
    desc = "在自定义 toolchain 中为某类工具追加候选可执行程序。",
    params = {
      "kind     string  工具类型，如 cc、cxx、ld、sh、ar。",
      "program  string  编译器/工具命令名，可按优先级列多个。",
    },
    example = 'toolchain("mycc")\n    add_toolset("cc", "clang", "gcc")\ntoolchain_end()',
    notes = {
      "若需覆盖已有工具定义，请改用 set_toolset。",
    },
  },
  add_undefines = {
    sig = "add_undefines(macro: string, ..., opt?: table) → nil",
    desc = "取消指定预处理宏定义（-U / /U）。",
    params = {
      "macro  string  要取消定义的宏名。",
      "opt    table?  可选 {public = true}。",
    },
    example = 'add_undefines("DEBUG", "MIN")',
    notes = {
      "可用于屏蔽全局默认注入或上游传递的冲突宏。",
    },
  },
  add_urls = {
    sig = "add_urls(url: string, ..., opt?: table) → nil",
    desc = "在 package 中添加源码或归档下载地址（支持多个镜像与版本占位符）。",
    params = {
      "url  string  下载地址，支持 $(version) 占位符。",
      "opt  table?  可选 {alias = ..., version = func}。",
    },
    example = 'add_urls("https://github.com/org/lib/archive/refs/tags/v$(version).tar.gz")',
    notes = {
      "添加多个 URL 时下载失败会自动按顺序切换备用镜像。",
    },
  },
  add_values = {
    sig = "add_values(name: string, value: any, ...) → nil",
    desc = "向目标追加自定义键值元数据，供规则或脚本读取。",
    params = {
      "name   string  自定义键名，建议带命名空间前缀（如 app.assets）。",
      "value  any     要追加的值，可传入多个。",
    },
    example = 'add_values("app.assets", "res/icons", "res/fonts")',
    notes = {
      "在回调中用 target:values(name) 读取；若要覆盖旧值请用 set_values。",
    },
  },
  add_vectorexts = {
    sig = "add_vectorexts(ext: string, ...) → nil",
    desc = "启用目标 CPU 向量化指令集扩展（SIMD）。",
    params = {
      "ext  string  如 sse、sse2、avx、avx2、avx512、neon、all。",
    },
    example = 'add_vectorexts("sse2", "avx2")',
    notes = {
      "跨平台自动映射到对应编译器标志；传 \"all\" 会尝试启用当前架构可用扩展。",
    },
  },
  add_versionfiles = {
    sig = "add_versionfiles(file: string, ...) → nil",
    desc = "在 package 中从外部文件批量加载版本号与校验值列表。",
    params = {
      "file  string  版本列表文件路径（每行 'version sha256'）。",
    },
    example = 'add_versionfiles("versions.txt")',
    notes = {
      "适合维护大量历史版本的包定义，保持 xmake.lua 简洁。",
    },
  },
  add_versions = {
    sig = "add_versions(version: string, sha256: string) → nil",
    desc = "在 package 中登记支持的版本号及其下载包 SHA256 校验值。",
    params = {
      "version  string  版本号（如 '1.3.1'，可带 URL 别名如 'github:1.3.1'）。",
      "sha256   string  对应源码归档的 SHA256 或 Git commit/tag。",
    },
    example = 'add_versions("1.3.1", "9a93b2b7dfdac77ceba5a558a580e74667dd6fede4585b91eefb60f03b72df23")',
    notes = {
      "与 add_urls 配合使用，确保下载产物完整性。",
    },
  },
  add_zcflags = {
    sig = "add_zcflags(flag: string, ..., opt?: table) → nil",
    desc = "添加 Zig 编译器选项。",
    params = {
      "flag  string  Zig 编译标志。",
      "opt   table?  可选 {force = true}。",
    },
    example = 'add_zcflags("-OReleaseFast")',
    notes = {
      "仅在构建 Zig 目标时生效。",
    },
  },
}
