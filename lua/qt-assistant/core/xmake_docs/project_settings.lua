-- Xmake 中文 API 文档：set_*、remove_*、作用域、查询判断、内置变量与沙箱函数
return {
  arch = {
    sig = "$(arch) → string",
    desc = "内置路径/配置变量，展开为当前目标架构（如 x64、arm64、x86）。",
    params = {
      "用法  在配置字符串中写成 $(arch)。",
    },
    example = 'add_linkdirs("lib/$(plat)/$(arch)")',
    notes = {
      "可通过 xmake f -a arm64 切换；在脚本回调中请用 target:arch() 或 get_config(\"arch\")。",
    },
  },
  assert = {
    sig = "assert(cond: any, msg?: string, ...) → any",
    desc = "断言条件为真，否则格式化抛出错误并中止脚本执行。",
    params = {
      "cond  any      待检查的条件值（非 false/nil 为真）。",
      "msg   string?  可选错误提示，支持 string.format 占位符。",
    },
    example = 'assert(os.isfile("config.ini"), "缺少配置文件: %s", "config.ini")',
    notes = {
      "在脚本域中支持直接传格式化参数，无需手动套 string.format。",
    },
  },
  builddir = {
    sig = "$(builddir) → string",
    desc = "内置配置变量，展开为当前构建输出根目录（默认 build）。",
    params = {
      "用法  在路径配置中写成 $(builddir)。",
    },
    example = 'set_targetdir("$(builddir)/$(plat)/$(arch)/$(mode)")',
    notes = {
      "可通过 xmake f -o custom_build 自定义构建输出目录。",
    },
  },
  catch = {
    sig = "catch(handler: fun(errors: string)) → table",
    desc = "配合 try {} 块捕获脚本域抛出的异常错误。",
    params = {
      "handler  function  异常处理函数，参数 errors 为错误信息字符串。",
    },
    example = 'try {\n    function() os.run("tool --check") end,\n    catch { function(errors) print("失败:", errors) end }\n}',
    notes = {
      "仅在脚本域（on_load/on_build/task 等）中可用，常与 finally 联用。",
    },
  },
  cprint = {
    sig = "cprint(fmt: string, ...) → nil",
    desc = "向终端输出带颜色/样式标记的格式化文本并自动换行。",
    params = {
      "fmt  string  支持 ${green}、${red}、${bright}、${clear} 等颜色标记及 %s。",
      "...  any     格式化参数。",
    },
    example = 'cprint("${bright green}Build OK:${clear} %s", target:name())',
    notes = {
      "若不需要末尾自动换行，请使用 cprintf。",
    },
  },
  cprintf = {
    sig = "cprintf(fmt: string, ...) → nil",
    desc = "向终端输出带颜色/样式标记的格式化文本（不自动换行）。",
    params = {
      "fmt  string  支持 ${color} 标记与格式化占位符。",
      "...  any     格式化参数。",
    },
    example = 'cprintf("${yellow}Progress: %d%%\\r", 80)',
    notes = {
      "适合进度刷新或分段拼接彩色输出；换行版为 cprint。",
    },
  },
  del_files = {
    sig = "del_files(pattern: string, ...) → nil",
    desc = "从当前目标的源文件列表中移除匹配项（remove_files 的旧别名）。",
    params = {
      "pattern  string  要移除的文件路径或通配符。",
    },
    example = 'add_files("src/**.cpp")\ndel_files("src/legacy/**.cpp")',
    notes = {
      "新工程建议优先使用语义更统一的 remove_files。",
    },
  },
  dprint = {
    sig = "dprint(fmt: string, ...) → nil",
    desc = "仅在诊断模式（xmake -D / --diagnosis）下输出调试日志并换行。",
    params = {
      "fmt  string  格式化字符串。",
      "...  any     格式化参数。",
    },
    example = 'dprint("resolved sdk: %s", sdkdir)',
    notes = {
      "普通构建时静默，不污染正常输出；不换行版为 dprintf。",
    },
  },
  dprintf = {
    sig = "dprintf(fmt: string, ...) → nil",
    desc = "仅在诊断模式（xmake -D）下输出调试文本（不自动换行）。",
    params = {
      "fmt  string  格式化字符串。",
      "...  any     格式化参数。",
    },
    example = 'dprintf("flag=%s ", flag)',
    notes = {
      "需要自动换行时请使用 dprint。",
    },
  },
  finally = {
    sig = "finally(handler: fun(ok: boolean, errors?: string)) → table",
    desc = "配合 try {} 块定义无论成功或异常都会执行的清理逻辑。",
    params = {
      "handler  function  收尾函数，接收 (ok, errors) 状态参数。",
    },
    example = 'try {\n    function() os.cp(src, dst) end,\n    finally { function(ok) os.tryrm(tmp) end }\n}',
    notes = {
      "适合释放临时文件、恢复工作目录等收尾动作。",
    },
  },
  find_package = {
    sig = "find_package(name: string, opt?: table) → table?",
    desc = "在脚本域按包名查找系统、第三方或包管理器中的单个库信息。",
    params = {
      "name  string  包名，支持前缀如 pkgconfig::zlib、cmake::Qt6。",
      "opt   table?  可选 {plat, arch, mode, version, linkdirs, includedirs}。",
    },
    example = 'local pkg = find_package("zlib")\nif pkg then print(pkg.links, pkg.includedirs) end',
    notes = {
      "返回包含 links/linkdirs/includedirs/defines/version 的信息表，未找到返回 nil。",
    },
  },
  find_packages = {
    sig = "find_packages(name: string, ..., opt?: table) → table?",
    desc = "在脚本域批量查找多个外部库并合并返回其配置信息。",
    params = {
      "name  string  一个或多个包名。",
      "opt   table?  可选查找参数表（放末尾）。",
    },
    example = 'local pkgs = find_packages("zlib", "openssl")',
    notes = {
      "与 find_package 类似，适合一次性探测多个依赖。",
    },
  },
  get_config = {
    sig = "get_config(name: string) → any",
    desc = "读取当前 xmake 配置值（内置配置如 mode/arch/plat 或自定义 option）。",
    params = {
      "name  string  配置项名称。",
    },
    example = 'local mode = get_config("mode")\nlocal qt = get_config("qt")',
    notes = {
      "若仅判断开关是否启用，用 has_config(name) 更简洁。",
    },
  },
  has_config = {
    sig = "has_config(name: string, ...) → boolean",
    desc = "判断一个或多个配置项/option 是否已启用（非 nil 且非 false）。",
    params = {
      "name  string  配置项名称，传多个时只要任一启用即返回 true。",
    },
    example = 'if has_config("logging") then\n    add_defines("ENABLE_LOGGING=1")\nend',
    notes = {
      "如需比对具体取值，请改用 is_config(name, value)。",
    },
  },
  has_package = {
    sig = "has_package(name: string, ...) → boolean",
    desc = "判断通过 add_requires 声明的包是否已成功安装并可用。",
    params = {
      "name  string  包名或 alias，可传入多个。",
    },
    example = 'add_requires("fmt", {optional = true})\nif has_package("fmt") then\n    add_defines("USE_FMT=1")\nend',
    notes = {
      "常用于可选依赖（optional = true）的条件编译分支。",
    },
  },
  import = {
    sig = "import(module: string, opt?: table) → table?",
    desc = "在脚本域动态导入内置模块或项目自定义模块。",
    params = {
      "module  string  模块路径，如 lib.detect.find_tool、core.base.json。",
      "opt     table?  可选 {alias = ..., rootdir = ..., anonymous = true, try = true}。",
    },
    example = 'import("lib.detect.find_tool")\nlocal cmake = find_tool("cmake")',
    notes = {
      "默认直接绑定到当前函数作用域；传 anonymous = true 则作为返回值而不污染当前作用域。",
    },
  },
  includes = {
    sig = "includes(path: string, ...) → nil",
    desc = "加载子目录中的 xmake.lua 或指定的 .lua 配置文件，用于拆分工程。",
    params = {
      "path  string  相对路径、目录或通配模式（如 'src/*'、'mk/*.lua'）。",
    },
    example = 'includes("mk/common.lua")\nincludes("modules/*")',
    notes = {
      "每个被包含的子脚本拥有独立作用域，顶层配置不会意外污染兄弟目录。",
    },
  },
  inherit = {
    sig = "inherit(module: string, opt?: table) → nil",
    desc = "在自定义脚本模块中继承父模块接口，实现模块复用与方法覆写。",
    params = {
      "module  string  父模块路径。",
      "opt     table?  可选 {rootdir = ...}。",
    },
    example = 'inherit("core.tool.compiler")',
    notes = {
      "仅在编写 Xmake 扩展模块或自定义工具链/平台模块时使用。",
    },
  },
  interp_add_scopeapis = {
    sig = "interp_add_scopeapis(apis: table) → nil",
    desc = "解释器内置接口：向描述域注册自定义作用域 API。",
    params = {
      "apis  table  按类型分组的 API 定义表。",
    },
    example = 'interp_add_scopeapis({values = {"target.set_custom"}})',
    notes = {
      "属于 Xmake 解释器底层扩展接口，普通工程极少直接调用。",
    },
  },
  interp_get_scopekind = {
    sig = "interp_get_scopekind() → string?",
    desc = "解释器内置接口：获取当前所处描述作用域的类型（如 target/option）。",
    params = {
      "返回  string?  当前作用域类型名，处于根作用域时返回 nil。",
    },
    example = 'local kind = interp_get_scopekind()',
    notes = {
      "用于编写通用的描述域辅助函数以判断调用上下文。",
    },
  },
  interp_get_scopename = {
    sig = "interp_get_scopename() → string?",
    desc = "解释器内置接口：获取当前所处描述作用域的名称。",
    params = {
      "返回  string?  当前 target/option/rule 等的名称，根作用域返回 nil。",
    },
    example = 'local name = interp_get_scopename()',
    notes = {
      "常与 interp_get_scopekind 配合使用。",
    },
  },
  interp_restore_scope = {
    sig = "interp_restore_scope(scope: table) → nil",
    desc = "解释器内置接口：恢复先前由 interp_save_scope 保存的作用域状态。",
    params = {
      "scope  table  先前保存的作用域快照对象。",
    },
    example = 'local saved = interp_save_scope()\n-- 临时切换作用域\ninterp_restore_scope(saved)',
    notes = {
      "需与 interp_save_scope 成对调用，避免破坏描述域嵌套状态。",
    },
  },
  interp_save_scope = {
    sig = "interp_save_scope() → table",
    desc = "解释器内置接口：保存当前描述作用域快照，供后续恢复。",
    params = {
      "返回  table  当前作用域状态对象。",
    },
    example = 'local saved = interp_save_scope()\ninterp_restore_scope(saved)',
    notes = {
      "配合 interp_restore_scope 在宏式辅助函数中隔离作用域。",
    },
  },
  is_arch = {
    sig = "is_arch(arch: string, ...) → boolean",
    desc = "判断当前目标架构是否匹配给定名称（支持 Lua 模式匹配）。",
    params = {
      "arch  string  架构名，如 x64、x86_64、arm64、arm.*，可传多个。",
    },
    example = 'if is_arch("x64", "x86_64") then\n    add_defines("APP_X64=1")\nend',
    notes = {
      "传入多个参数时满足任意一个即返回 true。",
    },
  },
  is_config = {
    sig = "is_config(name: string, value: any, ...) → boolean",
    desc = "判断指定配置项的当前值是否等于给定的某个值。",
    params = {
      "name   string  配置项名，如 toolchain、backend。",
      "value  any     期望值，可传入多个候选值。",
    },
    example = 'if is_config("toolchain", "msvc", "clang-cl") then\n    add_cxflags("/utf-8")\nend',
    notes = {
      "若只需检查开关是否为真，使用 has_config 更简洁。",
    },
  },
  is_cross = {
    sig = "is_cross() → boolean",
    desc = "判断当前构建是否为交叉编译（目标平台或架构不同于宿主机）。",
    params = {
      "返回  boolean  交叉编译返回 true，本机编译返回 false。",
    },
    example = 'if not is_cross() then\n    add_tests("unit")\nend',
    notes = {
      "交叉编译时常用于跳过无法在本机直接运行的代码生成器或测试。",
    },
  },
  is_host = {
    sig = "is_host(host: string, ...) → boolean",
    desc = "判断运行 Xmake 的宿主机操作系统。",
    params = {
      "host  string  宿主机系统名：windows、linux、macosx、bsd 等。",
    },
    example = 'if is_host("windows") then\n    print("Running on Windows host")\nend',
    notes = {
      "区别于 is_plat：is_host 判断编译机系统，is_plat 判断产物目标平台。",
    },
  },
  is_kind = {
    sig = "is_kind(kind: string, ...) → boolean",
    desc = "判断当前全局配置的目标产物类型（如通过 xmake f -k shared 指定）。",
    params = {
      "kind  string  产物类型：static、shared、binary 等。",
    },
    example = 'if is_kind("shared") then\n    add_defines("APP_SHARED=1")\nend',
    notes = {
      "常与 set_kind(\"$(kind)\") 配合，允许用户通过命令行切换静/动态库。",
    },
  },
  is_mode = {
    sig = "is_mode(mode: string, ...) → boolean",
    desc = "判断当前构建模式是否匹配给定名称。",
    params = {
      "mode  string  模式名，如 debug、release、releasedbg、minsizerel。",
    },
    example = 'if is_mode("debug") then\n    add_defines("APP_DEBUG=1")\nend',
    notes = {
      "可传多个模式名，匹配任一即返回 true。",
    },
  },
  is_os = {
    sig = "is_os(osname: string, ...) → boolean",
    desc = "判断当前目标操作系统类型。",
    params = {
      "osname  string  系统名：windows、linux、macosx、ios、android 等。",
    },
    example = 'if is_os("windows") then\n    add_defines("WIN32_LEAN_AND_MEAN")\nend',
    notes = {
      "交叉编译到 mingw/msys 时 is_plat(\"mingw\") 为真，同时 is_os(\"windows\") 也为真。",
    },
  },
  is_plat = {
    sig = "is_plat(plat: string, ...) → boolean",
    desc = "判断当前目标构建平台。",
    params = {
      "plat  string  平台名：windows、linux、macosx、mingw、android、iphoneos、wasm 等。",
    },
    example = 'if is_plat("windows", "mingw") then\n    add_defines("NOMINMAX")\nend',
    notes = {
      "与 is_host 区分：交叉编译时目标平台可能与宿主机不同。",
    },
  },
  is_subhost = {
    sig = "is_subhost(subhost: string, ...) → boolean",
    desc = "判断宿主机的子系统环境（如 Windows 下的 msys、cygwin）。",
    params = {
      "subhost  string  子系统名：msys、cygwin、windows、linux 等。",
    },
    example = 'if is_subhost("msys", "cygwin") then\n    print("POSIX shell on Windows")\nend',
    notes = {
      "在 MSYS2/Cygwin 中运行 Windows 版 Xmake 时，is_host 为 windows，is_subhost 为 msys/cygwin。",
    },
  },
  mode = {
    sig = "$(mode) → string",
    desc = "内置配置变量，展开为当前构建模式名（如 debug、release）。",
    params = {
      "用法  在路径或字符串配置中写成 $(mode)。",
    },
    example = 'set_targetdir("$(builddir)/$(mode)")',
    notes = {
      "可通过 xmake f -m release 切换，脚本回调中可用 get_config(\"mode\")。",
    },
  },
  namespace = {
    sig = "namespace(name?: string, opt?: table) → nil",
    desc = "打开命名空间作用域，隔离其内定义的目标、规则与选项名称。",
    params = {
      "name  string?  命名空间名称，支持嵌套（如 'ns1', 'ns2'）。",
      "opt   table?   可选配置表。",
    },
    example = 'namespace("demo")\n    target("app")\n        set_kind("binary")\nnamespace_end()',
    notes = {
      "配合 namespace_end() 结束；引用命名空间内目标时写作 \"demo::app\"。",
    },
  },
  namespace_end = {
    sig = "namespace_end() → nil",
    desc = "显式结束当前 namespace 作用域，回到上一层命名空间。",
    params = {
      "无参数。",
    },
    example = 'namespace("demo")\n    includes("sub")\nnamespace_end()',
    notes = {
      "建议与 namespace() 成对使用，避免后续目标落入命名空间内。",
    },
  },
  option = {
    sig = "option(name: string, opt?: table) → nil",
    desc = "声明一个可配置选项，支持命令行开关、菜单显示及编译器特性探测。",
    params = {
      "name  string  选项名（可通过 xmake f --name=y 切换）。",
      "opt   table?  可选内联配置，如 {default = false, showmenu = true}。",
    },
    example = 'option("camera")\n    set_default(true)\n    set_showmenu(true)\noption_end()',
    notes = {
      "用 option_end() 结束作用域；用 has_config / get_config 读取，或通过 add_options 绑定到目标。",
    },
  },
  option_end = {
    sig = "option_end() → nil",
    desc = "结束当前 option 定义作用域，后续配置回到全局作用域。",
    params = {
      "无参数。",
    },
    example = 'option("logging")\n    set_default(false)\noption_end()',
    notes = {
      "省略 option_end() 会导致后面写的全局配置误落入该 option 中。",
    },
  },
  package = {
    sig = "package(name: string) → nil",
    desc = "声明一个自定义依赖包定义（用于本地包或私有仓库）。",
    params = {
      "name  string  包名称，与 add_requires(name) 对应。",
    },
    example = 'package("mylib")\n    set_urls("https://example.com/mylib-$(version).tar.gz")\n    add_versions("1.0.0", "e3b0...")\n    on_install(function(pkg) end)\npackage_end()',
    notes = {
      "需用 package_end() 结束定义，支持 on_fetch/on_install/on_test 等完整生命周期。",
    },
  },
  package_end = {
    sig = "package_end() → nil",
    desc = "结束当前 package 定义作用域，返回外层作用域。",
    params = {
      "无参数。",
    },
    example = 'package("mylib")\n    set_kind("library", {headeronly = true})\npackage_end()',
    notes = {
      "应与 package() 成对使用，避免后续目标配置被误归入包定义。",
    },
  },
  plat = {
    sig = "$(plat) → string",
    desc = "内置配置变量，展开为当前目标平台名（如 windows、linux、macosx）。",
    params = {
      "用法  在路径或配置字符串中写成 $(plat)。",
    },
    example = 'add_linkdirs("lib/$(plat)/$(arch)")',
    notes = {
      "可通过 xmake f -p linux 切换；脚本回调中请用 target:plat() 或 get_config(\"plat\")。",
    },
  },
  print = {
    sig = "print(fmt: any, ...) → nil",
    desc = "向标准输出打印信息并换行；首参含 % 占位符时自动按格式化输出。",
    params = {
      "fmt  any  要打印的值或格式化字符串（如 'count=%d'）。",
      "...  any  附加值或格式化参数。",
    },
    example = 'print("building %s (%s)", target:name(), target:arch())',
    notes = {
      "直接传 table 时会自动美观缩进打印；带颜色输出请用 cprint。",
    },
  },
  printf = {
    sig = "printf(fmt: string, ...) → nil",
    desc = "向标准输出格式化打印文本（不自动换行）。",
    params = {
      "fmt  string  格式化字符串（string.format 语法）。",
      "...  any     格式化参数。",
    },
    example = 'printf("step %d/%d\\n", 1, 3)',
    notes = {
      "与 print 的区别是不自动附加换行符。",
    },
  },
  projectdir = {
    sig = "$(projectdir) → string",
    desc = "内置配置变量，展开为当前项目根目录路径。",
    params = {
      "用法  在配置字符串中写成 $(projectdir)。",
    },
    example = 'add_includedirs("$(projectdir)/include")',
    notes = {
      "无论在多深层的子目录 xmake.lua 中使用，始终指向顶层工程根目录；脚本域可用 os.projectdir()。",
    },
  },
  raise = {
    sig = "raise(msg?: string, ...) → nil",
    desc = "抛出格式化异常错误并中止当前执行（可被 try/catch 捕获）。",
    params = {
      "msg  string?  错误消息，支持 %s/%d 等格式化占位符。",
      "...  any      格式化参数。",
    },
    example = 'if not sdk then\n    raise("未找到 SDK 路径: %s", name)\nend',
    notes = {
      "等价于 os.raise，在脚本域可直接使用无需前缀。",
    },
  },
  remove_configfiles = {
    sig = "remove_configfiles(pattern: string, ...) → nil",
    desc = "从当前目标已添加的配置模板列表中排除匹配项。",
    params = {
      "pattern  string  要移除的模板路径或通配符。",
    },
    example = 'add_configfiles("config/*.in")\nremove_configfiles("config/test.h.in")',
    notes = {
      "用于在批量 add_configfiles 后精准剔除部分模板。",
    },
  },
  remove_extrafiles = {
    sig = "remove_extrafiles(pattern: string, ...) → nil",
    desc = "从当前目标的额外文件列表中排除匹配项。",
    params = {
      "pattern  string  要排除的文件路径或通配符。",
    },
    example = 'add_extrafiles("docs/**.md")\nremove_extrafiles("docs/internal/**.md")',
    notes = {
      "与 add_extrafiles 配对使用。",
    },
  },
  remove_files = {
    sig = "remove_files(pattern: string, ...) → nil",
    desc = "从当前目标的源文件集合中排除匹配的文件。",
    params = {
      "pattern  string  要排除的路径或通配模式（支持 * / **）。",
    },
    example = 'add_files("src/**.cpp")\nremove_files("src/tests/**.cpp")',
    notes = {
      "优先用 remove_files 替代旧的 del_files；匹配顺序在 add_files 之后生效。",
    },
  },
  remove_headerfiles = {
    sig = "remove_headerfiles(pattern: string, ...) → nil",
    desc = "从当前目标已登记的头文件集合中排除匹配项。",
    params = {
      "pattern  string  要排除的头文件路径或通配符。",
    },
    example = 'add_headerfiles("include/**.h")\nremove_headerfiles("include/internal/**.h")',
    notes = {
      "避免私有内部头文件被一并安装或导出。",
    },
  },
  remove_installfiles = {
    sig = "remove_installfiles(pattern: string, ...) → nil",
    desc = "从当前目标的安装文件列表中排除匹配项。",
    params = {
      "pattern  string  要排除的安装文件路径或通配符。",
    },
    example = 'add_installfiles("assets/**")\nremove_installfiles("assets/**.psd")',
    notes = {
      "常用于排除设计稿、临时文件等不应随软件发布的内容。",
    },
  },
  rule = {
    sig = "rule(name: string) → nil",
    desc = "定义可复用的自定义构建规则，随后可在目标中通过 add_rules 应用。",
    params = {
      "name  string  规则名称（建议带前缀如 my.codegen）。",
    },
    example = 'rule("report")\n    after_build(function(t) print(t:name()) end)\nrule_end()',
    notes = {
      "支持 set_extensions 绑定扩展名，以及 on_build_file/after_build 等回调。",
    },
  },
  rule_end = {
    sig = "rule_end() → nil",
    desc = "结束当前自定义 rule 作用域，后续设置回到外层作用域。",
    params = {
      "无参数。",
    },
    example = 'rule("report")\n    after_build(function(t) print(t:name()) end)\nrule_end()',
    notes = {
      "应与 rule() 成对出现，防止外层配置落入规则作用域。",
    },
  },
  set_allowedarchs = {
    sig = "set_allowedarchs(arch: string, ...) → nil",
    desc = "限制项目允许构建的目标架构列表（可按平台分别限定）。",
    params = {
      "arch  string  允许的架构，如 'x64'、'arm64' 或 'windows|x64'。",
    },
    example = 'set_allowedarchs("x64", "arm64")\nset_allowedarchs("windows|x64", "linux|x86_64")',
    notes = {
      "用户通过 xmake f -a 指定不在列表内的架构时会报错提示。",
    },
  },
  set_allowedmodes = {
    sig = "set_allowedmodes(mode: string, ...) → nil",
    desc = "限制项目允许使用的构建模式列表。",
    params = {
      "mode  string  允许的模式名，如 debug、release、releasedbg。",
    },
    example = 'set_allowedmodes("debug", "release", "releasedbg")',
    notes = {
      "防止误拼模式名导致产生无效配置目录。",
    },
  },
  set_allowedplats = {
    sig = "set_allowedplats(plat: string, ...) → nil",
    desc = "限制项目允许构建的目标平台列表。",
    params = {
      "plat  string  允许的平台名，如 windows、linux、macosx。",
    },
    example = 'set_allowedplats("windows", "linux")',
    notes = {
      "适合仅支持特定操作系统的桌面或驱动项目。",
    },
  },
  set_arch = {
    sig = "set_arch(arch: string) → nil",
    desc = "为单个目标或包强制覆盖目标架构。",
    params = {
      "arch  string  目标架构名，如 x64、x86、arm64。",
    },
    example = 'target("host_tool")\n    set_plat(os.host())\n    set_arch(os.arch())\ntarget_end()',
    notes = {
      "交叉编译时常用来强制辅助代码生成工具按宿主机架构编译。",
    },
  },
  set_archs = {
    sig = "set_archs(arch: string, ...) → nil",
    desc = "在自定义 toolchain 中声明该工具链支持的架构列表。",
    params = {
      "arch  string  支持的架构名，可传入多个。",
    },
    example = 'toolchain("arm-gcc")\n    set_archs("arm", "arm64")\ntoolchain_end()',
    notes = {
      "帮助 Xmake 在工具链选择阶段校验架构兼容性。",
    },
  },
  set_autogendir = {
    sig = "set_autogendir(dir: string) → nil",
    desc = "设置目标自动生成中间文件（如 MOC/UIC/IDL 产物）的输出目录。",
    params = {
      "dir  string  自动生成目录路径。",
    },
    example = 'set_autogendir("$(builddir)/autogen/$(targetname)")',
    notes = {
      "规则脚本可通过 target:autogendir() 读取该路径。",
    },
  },
  set_base = {
    sig = "set_base(name: string) → nil",
    desc = "在 package 中指定继承自另一个已有包定义，只覆写差异部分。",
    params = {
      "name  string  父包名称。",
    },
    example = 'package("my_zlib")\n    set_base("zlib")\n    add_versions("1.3.1", "9a93...")\npackage_end()',
    notes = {
      "非常适合基于官方包微调版本、补丁或编译参数。",
    },
  },
  set_basename = {
    sig = "set_basename(name: string) → nil",
    desc = "设置产物文件的基本名称（不含前后缀），不改变逻辑目标名。",
    params = {
      "name  string  产物基础文件名，如 Demo（输出 Demo.exe / libDemo.so）。",
    },
    example = 'target("app")\n    set_basename("MyDemo")\ntarget_end()',
    notes = {
      "如需完全自定义带扩展名的最终文件名，请改用 set_filename。",
    },
  },
  set_bindir = {
    sig = "set_bindir(dir: string) → nil",
    desc = "在自定义 toolchain 中指定编译器可执行程序所在 bin 目录。",
    params = {
      "dir  string  工具链 bin 目录路径。",
    },
    example = 'toolchain("mygcc")\n    set_bindir("/opt/mygcc/bin")\ntoolchain_end()',
    notes = {
      "与 set_sdkdir 配合定位交叉编译工具链。",
    },
  },
  set_cachedir = {
    sig = "set_cachedir(dir: string) → nil",
    desc = "在 package 中自定义该包的下载与解压缓存目录。",
    params = {
      "dir  string  缓存目录路径。",
    },
    example = 'package("bigsdk")\n    set_cachedir("$(builddir)/pkg_cache")\npackage_end()',
    notes = {
      "默认由 Xmake 全局缓存管理，仅在需要项目隔离缓存时设置。",
    },
  },
  set_category = {
    sig = "set_category(name: string) → nil",
    desc = "设置 option 在配置菜单中的分组名，或设置 task 的任务分类。",
    params = {
      "name  string  分类名称，如 'root menu/logging' 或 'plugin'。",
    },
    example = 'option("logging")\n    set_showmenu(true)\n    set_category("features")\noption_end()',
    notes = {
      "在 option 中仅影响 xmake f --menu 界面分组；在 task 中用于区分 plugin/action。",
    },
  },
  set_config = {
    sig = "set_config(name: string, value: any) → nil",
    desc = "在描述域直接设置配置项默认值（不覆写用户命令行显式指定值）。",
    params = {
      "name   string  配置项名称，如 qt、vs_runtime。",
      "value  any     默认配置值。",
    },
    example = 'set_config("qt", "C:/Qt/6.8.0/msvc2022_64")',
    notes = {
      "优先级低于命令行 xmake f --name=... 传入的值。",
    },
  },
  set_configdir = {
    sig = "set_configdir(dir: string) → nil",
    desc = "指定 add_configfiles 生成配置文件的输出目录。",
    params = {
      "dir  string  输出目录，建议放到 $(builddir) 下避免污染源码树。",
    },
    example = 'set_configdir("$(builddir)/generated")\nadd_configfiles("config.h.in")',
    notes = {
      "配置头文件生成后记得配合 add_includedirs 添加该目录。",
    },
  },
  set_configvar = {
    sig = "set_configvar(name: string, value: any, opt?: table) → nil",
    desc = "设置配置模板（add_configfiles）中的替换变量值。",
    params = {
      "name   string  模板变量名，对应 ${name} 或 #cmakedefine name。",
      "value  any     替换值（string/number/boolean）。",
      "opt    table?  可选 {quote = true} 控制是否自动加引号。",
    },
    example = 'set_configvar("APP_NAME", "Demo")\nset_configvar("ENABLE_LOG", 1)\nadd_configfiles("config.h.in")',
    notes = {
      "在 option 作用域内设置时，仅当该 option 启用才会写入模板变量。",
    },
  },
  set_cross = {
    sig = "set_cross(prefix: string) → nil",
    desc = "在自定义 toolchain 中指定交叉编译工具前缀（如 arm-linux-gnueabihf-）。",
    params = {
      "prefix  string  工具链命令前缀（末尾通常带连字符 -）。",
    },
    example = 'toolchain("arm-linux")\n    set_sdkdir("/opt/arm-gcc")\n    set_cross("arm-linux-gnueabihf-")\ntoolchain_end()',
    notes = {
      "Xmake 会自动用此前缀拼接 gcc、g++、ar、ld 等工具名。",
    },
  },
  set_default = {
    sig = "set_default(value: boolean|string) → nil",
    desc = "在 target 中控制是否默认构建；在 option 中设置选项默认值。",
    params = {
      "true/false  boolean  target 是否默认构建，或布尔 option 的默认开关。",
      "value       string   多值 option 的默认取值。",
    },
    example = 'target("bench")\n    set_default(false)\ntarget_end()',
    notes = {
      "target 设为 false 后，执行 xmake 不构建它，但被其他目标 add_deps 依赖或显式 xmake build bench 时仍会构建。",
    },
  },
  set_defaultarchs = {
    sig = "set_defaultarchs(arch: string, ...) → nil",
    desc = "设置项目未指定 -a 参数时的默认目标架构（支持按平台区分）。",
    params = {
      "arch  string  架构名，如 'x64'、'windows|x64'、'iphoneos|arm64'。",
    },
    example = 'set_defaultarchs("x64", "iphoneos|arm64")',
    notes = {
      "仅在用户未通过 xmake f -a 显式指定架构时生效。",
    },
  },
  set_defaultmode = {
    sig = "set_defaultmode(mode: string) → nil",
    desc = "设置项目默认构建模式（未传 xmake f -m 时使用）。",
    params = {
      "mode  string  默认模式名，如 debug 或 release。",
    },
    example = 'set_defaultmode("debug")',
    notes = {
      "Xmake 默认为 release，开发阶段设为 debug 可避免忘记带 -m debug。",
    },
  },
  set_defaultplat = {
    sig = "set_defaultplat(plat: string) → nil",
    desc = "设置项目默认构建平台（未传 xmake f -p 时使用）。",
    params = {
      "plat  string  默认平台名，如 windows、linux、cross、wasm。",
    },
    example = 'set_defaultplat("windows")',
    notes = {
      "嵌入式或 WebAssembly 专用工程常用来将默认平台设为 cross 或 wasm。",
    },
  },
  set_dependir = {
    sig = "set_dependir(dir: string) → nil",
    desc = "设置头文件增量依赖信息文件（.d）的存放目录。",
    params = {
      "dir  string  依赖缓存目录路径。",
    },
    example = 'set_dependir("$(builddir)/.deps")',
    notes = {
      "通常无需手动修改，仅在自定义目录布局时配置。",
    },
  },
  set_description = {
    sig = "set_description(desc: string, ...) → nil",
    desc = "为项目、option、package 或 toolchain 设置说明文本。",
    params = {
      "desc  string  单行或多行描述文本。",
    },
    example = 'option("logging")\n    set_showmenu(true)\n    set_description("启用运行时详细日志输出")\noption_end()',
    notes = {
      "在 option 中会显示在 xmake f --help 与交互配置菜单中。",
    },
  },
  set_enabled = {
    sig = "set_enabled(enabled: boolean) → nil",
    desc = "控制当前目标是否启用（设为 false 时彻底跳过配置与构建）。",
    params = {
      "enabled  boolean  true 启用，false 禁用目标。",
    },
    example = 'target("win_only")\n    set_enabled(is_plat("windows"))\ntarget_end()',
    notes = {
      "与 set_default(false) 不同：禁用后即使手动执行 xmake build 也不会构建。",
    },
  },
  set_encodings = {
    sig = "set_encodings(encoding: string, ...) → nil",
    desc = "设置源码与执行字符集编码（自动适配 MSVC /utf-8 与 GCC/Clang 参数）。",
    params = {
      "encoding  string  如 'utf-8'、'source:utf-8'、'target:utf-8'。",
    },
    example = 'set_encodings("utf-8")',
    notes = {
      "跨平台避免中文字符串字面量乱码的最简做法。",
    },
  },
  set_exceptions = {
    sig = "set_exceptions(mode: string, ...) → nil",
    desc = "配置 C++/ObjC 异常处理机制开关。",
    params = {
      "mode  string  'cxx'、'no-cxx'、'objc'、'no-objc'、'none'。",
    },
    example = 'set_exceptions("cxx")\n-- 嵌入式禁用异常：\nset_exceptions("no-cxx")',
    notes = {
      "自动映射到 MSVC /EHsc 或 GCC/Clang -fexceptions / -fno-exceptions。",
    },
  },
  set_extension = {
    sig = "set_extension(ext: string) → nil",
    desc = "自定义当前目标产物文件的扩展名（需带点号，如 .pyd、.dll）。",
    params = {
      "ext  string  目标文件扩展名，传空字符串可去掉扩展名。",
    },
    example = 'target("pymod")\n    set_kind("shared")\n    set_extension(".pyd")\ntarget_end()',
    notes = {
      "编写 Python 扩展模块或插件动态库时非常常用。",
    },
  },
  set_extensions = {
    sig = "set_extensions(ext: string, ...) → nil",
    desc = "在自定义 rule 中绑定该规则要处理的源文件扩展名。",
    params = {
      "ext  string  文件扩展名，如 '.proto'、'.ui'、'.glsl'。",
    },
    example = 'rule("glsl")\n    set_extensions(".vert", ".frag")\n    on_build_file(function(t, file) end)\nrule_end()',
    notes = {
      "绑定后目标通过 add_files 添加这些后缀的文件会自动交给该规则处理。",
    },
  },
  set_filename = {
    sig = "set_filename(filename: string) → nil",
    desc = "直接指定目标产物的完整文件名（含前缀与扩展名）。",
    params = {
      "filename  string  完整输出文件名，如 'plugin.so'、'tool.bin'。",
    },
    example = 'target("app")\n    set_filename("MyApp.bin")\ntarget_end()',
    notes = {
      "优先级高于 set_prefixname / set_basename / set_suffixname / set_extension。",
    },
  },
  set_formats = {
    sig = "set_formats(kind: string, format: string) → nil",
    desc = "在自定义 toolchain 中设置不同目标类型的默认文件名格式。",
    params = {
      "kind    string  目标类型：binary、static、shared、object、symbol。",
      "format  string  文件名模板，如 'lib%s.a'、'%s.elf'。",
    },
    example = 'toolchain("embedded")\n    set_formats("binary", "%s.elf")\ntoolchain_end()',
    notes = {
      "用于裸机/交叉编译工具链定制默认产物后缀。",
    },
  },
  set_fpmodels = {
    sig = "set_fpmodels(model: string, ...) → nil",
    desc = "设置浮点运算精度与优化模型。",
    params = {
      "model  string  'precise'、'fast'、'strict'、'except'、'noexcept'。",
    },
    example = 'set_fpmodels("fast")',
    notes = {
      "fast 对应 -ffast-math / /fp:fast，可提速但可能影响 NaN/IEEE754 严格语义。",
    },
  },
  set_group = {
    sig = "set_group(group: string) → nil",
    desc = "为目标设置逻辑分组，便于批量构建（xmake build -g）和 IDE 工程分类。",
    params = {
      "group  string  分组名，支持层级路径如 'tests/unit'。",
    },
    example = 'target("test_core")\n    set_group("tests")\ntarget_end()',
    notes = {
      "可通过 xmake build -g tests 或 xmake test -g tests 按组操作。",
    },
  },
  set_homepage = {
    sig = "set_homepage(url: string) → nil",
    desc = "在 package 或 toolchain 中声明项目主页 URL。",
    params = {
      "url  string  官方主页链接。",
    },
    example = 'package("zlib")\n    set_homepage("https://zlib.net")\npackage_end()',
    notes = {
      "用于包信息展示（xmake l core.package.package 等）。",
    },
  },
  set_installdir = {
    sig = "set_installdir(dir: string) → nil",
    desc = "设置目标执行 xmake install 时的默认安装根目录。",
    params = {
      "dir  string  安装目录路径。",
    },
    example = 'set_installdir("$(builddir)/dist")',
    notes = {
      "若命令行传了 xmake install -o dir，则以命令行为准。",
    },
  },
  set_installtips = {
    sig = "set_installtips(tips: string) → nil",
    desc = "在 package 中自定义安装失败或安装完成时的提示信息。",
    params = {
      "tips  string  提示文本。",
    },
    example = 'set_installtips("请先从官网安装 Vulkan SDK 并设置 VULKAN_SDK 环境变量")',
    notes = {
      "适合需要手动安装的闭源或驱动类 SDK 包。",
    },
  },
  set_kind = {
    sig = "set_kind(kind: string, opt?: table) → nil",
    desc = "设置目标、规则、包或工具链的类型。",
    params = {
      "target     'binary' | 'static' | 'shared' | 'object' | 'headeronly' | 'phony'。",
      "package    'library' | 'binary' | 'toolchain'（可带 {headeronly = true}）。",
      "toolchain  'standalone' | 'cross'。",
    },
    example = 'target("core")\n    set_kind("static")\ntarget_end()',
    notes = {
      "在 target 中决定最终链接方式；传 \"$(kind)\" 可随 xmake f -k 切换库类型。",
    },
  },
  set_languages = {
    sig = "set_languages(lang: LanguageStandard, ...) → nil",
    desc = "设置 C / C++ 等语言标准版本（支持到 C23 / clatest 与 C++23 / C++26 / cxxlatest）。",
    params = {
      "lang  string  如 'c11'、'c23'、'clatest'、'cxx17'、'cxx20'、'cxx23'、'cxx26'、'cxxlatest'。",
    },
    example = 'set_languages("c23", "cxx23")',
    notes = {
      "自动转换为 MSVC /std:c++23preview|/std:c++latest 或 GCC/Clang -std=c++23/-std=c++26；可同时传 C 和 C++ 标准。",
    },
  },
  set_license = {
    sig = "set_license(license: string) → nil",
    desc = "声明项目、目标或包的开源许可证标识（SPDX）。",
    params = {
      "license  string  许可证名称，如 'MIT'、'Apache-2.0'、'GPL-3.0'。",
    },
    example = 'set_license("MIT")',
    notes = {
      "打包分发或包仓库审核时会引用该字段。",
    },
  },
  set_menu = {
    sig = "set_menu(menu: table) → nil",
    desc = "在自定义 task 中配置命令行帮助菜单、用法和选项解析。",
    params = {
      "menu  table  {usage, description, options = {{short, long, kind, default, desc}, ...}}。",
    },
    example = 'task("hello")\n    set_menu({usage = "xmake hello [opts]", description = "问候任务", options = {{\'n\', "name", "kv", "world", "名称"}}})\n    on_run(function() import("core.base.option"); print(option.get("name")) end)\ntask_end()',
    notes = {
      "options 中 kind 支持 'k'(布尔开关)、'kv'(键值)、'v'(位置参数)、'vs'(多位置参数)。",
    },
  },
  set_objectdir = {
    sig = "set_objectdir(dir: string) → nil",
    desc = "指定编译中间目标文件（.o / .obj）的输出目录。",
    params = {
      "dir  string  对象文件目录，建议按 $(targetname) 隔离。",
    },
    example = 'set_objectdir("$(builddir)/obj/$(targetname)")',
    notes = {
      "多目标共用源码时按目标隔离对象目录可防止互相覆盖。",
    },
  },
  set_optimize = {
    sig = "set_optimize(level: string) → nil",
    desc = "设置编译器优化等级（跨平台自动映射 -O / /O 标志）。",
    params = {
      "level  'none' | 'fast' | 'faster' | 'fastest' | 'smallest' | 'aggressive'。",
    },
    example = 'if is_mode("release") then\n    set_optimize("fastest")\nelse\n    set_optimize("none")\nend',
    notes = {
      "fastest 对应 -O3 / /O2；smallest 对应 -Os / /O1。",
    },
  },
  set_options = {
    sig = "set_options(name: string, ...) → nil",
    desc = "覆盖设置目标所关联的 option 列表（替换此前绑定）。",
    params = {
      "name  string  选项名，可传入多个。",
    },
    example = 'set_options("logging", "tls")',
    notes = {
      "若需保留已有绑定并追加，请使用 add_options。",
    },
  },
  set_parallelize = {
    sig = "set_parallelize(enabled: boolean) → nil",
    desc = "在 package 中控制该包是否允许与其他包并行安装构建。",
    params = {
      "enabled  boolean  false 禁用并行安装，true 允许（默认）。",
    },
    example = 'package("heavy_sdk")\n    set_parallelize(false)\npackage_end()',
    notes = {
      "适合修改全局锁或占用大量内存/显存的包安装过程。",
    },
  },
  set_pcheader = {
    sig = "set_pcheader(header: string) → nil",
    desc = "为当前目标设置 C 语言预编译头（PCH）文件。",
    params = {
      "header  string  预编译头文件路径，如 'src/pch.h'。",
    },
    example = 'set_pcheader("src/pch.h")',
    notes = {
      "C++ 预编译头请使用 set_pcxxheader。",
    },
  },
  set_pcxxheader = {
    sig = "set_pcxxheader(header: string) → nil",
    desc = "为当前目标设置 C++ 预编译头（PCH）文件，显著加快大型工程编译。",
    params = {
      "header  string  C++ 预编译头文件路径，如 'src/pch.hpp'。",
    },
    example = 'target("app")\n    set_pcxxheader("src/pch.hpp")\ntarget_end()',
    notes = {
      "将稳定且高频包含的标准库或 Qt 头文件放入 pch.hpp 效果最佳。",
    },
  },
  set_plat = {
    sig = "set_plat(plat: string) → nil",
    desc = "为单个目标或包强制指定构建平台（覆盖全局配置）。",
    params = {
      "plat  string  平台名，如 windows、linux、macosx。",
    },
    example = 'target("host_gen")\n    set_plat(os.host())\n    set_arch(os.arch())\ntarget_end()',
    notes = {
      "常用于交叉编译项目中同时构建本机运行的代码生成器。",
    },
  },
  set_pmheader = {
    sig = "set_pmheader(header: string) → nil",
    desc = "为当前目标设置 Objective-C（.m）预编译头文件。",
    params = {
      "header  string  Objective-C 预编译头路径。",
    },
    example = 'set_pmheader("src/prefix.h")',
    notes = {
      "Objective-C++ 请使用 set_pmxxheader。",
    },
  },
  set_pmxxheader = {
    sig = "set_pmxxheader(header: string) → nil",
    desc = "为当前目标设置 Objective-C++（.mm）预编译头文件。",
    params = {
      "header  string  Objective-C++ 预编译头路径。",
    },
    example = 'set_pmxxheader("src/prefix.hpp")',
    notes = {
      "仅作用于 .mm 文件编译加速。",
    },
  },
  set_policy = {
    sig = "set_policy(name: string, value: any) → nil",
    desc = "设置 Xmake 内部构建/打包/包管理策略开关。",
    params = {
      "name   string  策略名，如 'build.warning'、'build.ccache'、'package.requires_lock'。",
      "value  any     策略值（boolean/string/number）。",
    },
    example = 'set_policy("build.warning", true)\nset_policy("build.optimization.lto", true)',
    notes = {
      "可用 xmake l core.project.policy.policies 查看当前版本支持的所有策略。",
    },
  },
  set_prefixdir = {
    sig = "set_prefixdir(dir: string, opt?: table) → nil",
    desc = "设置目标安装时的子目录布局（bin/lib/include 相对前缀）。",
    params = {
      "dir  string  安装子前缀目录（如 '/' 或 'demo'）。",
      "opt  table?  可选 {bindir = ..., libdir = ..., includedir = ...}。",
    },
    example = 'set_prefixdir("/", {bindir = "bin", libdir = "lib", includedir = "include"})',
    notes = {
      "细粒度控制 xmake install 后产物、库和头文件落盘位置。",
    },
  },
  set_prefixname = {
    sig = "set_prefixname(prefix: string) → nil",
    desc = "自定义目标产物的文件名前缀（如去掉 lib 前缀）。",
    params = {
      "prefix  string  前缀字符串，传空串 \"\" 可去除默认 lib 前缀。",
    },
    example = 'target("plugin")\n    set_kind("shared")\n    set_prefixname("")\ntarget_end()',
    notes = {
      "Linux/macOS 动态库默认带 lib 前缀，写插件时常设为空字符串。",
    },
  },
  set_project = {
    sig = "set_project(name: string) → nil",
    desc = "在根 xmake.lua 中声明当前工程名称。",
    params = {
      "name  string  工程名称。",
    },
    example = 'set_project("DemoSuite")\nset_version("1.2.0")',
    notes = {
      "单个构建产物名称由 target(\"...\") 指定，set_project 用于整套工程元数据与 IDE 解决方案名。",
    },
  },
  set_rules = {
    sig = "set_rules(name: string, ...) → nil",
    desc = "覆盖设置目标使用的规则列表（替换此前添加的规则）。",
    params = {
      "name  string  规则名称，可传入多个。",
    },
    example = 'set_rules("c++")',
    notes = {
      "常规场景更推荐使用追加语义的 add_rules。",
    },
  },
  set_runargs = {
    sig = "set_runargs(arg: string, ...) → nil",
    desc = "设置执行 xmake run 时传递给目标程序的默认命令行参数。",
    params = {
      "arg  string  默认命令行参数，可传入多个。",
    },
    example = 'set_runargs("--port", "8080", "--verbose")',
    notes = {
      "命令行显式传参 xmake run target -- ... 时会覆盖默认参数。",
    },
  },
  set_rundir = {
    sig = "set_rundir(dir: string) → nil",
    desc = "设置执行 xmake run 或调试运行时的工作目录。",
    params = {
      "dir  string  工作目录路径，如 '$(projectdir)' 或 '$(targetdir)'。",
    },
    example = 'set_rundir("$(projectdir)")',
    notes = {
      "解决程序使用相对路径读取配置文件或资源目录的问题。",
    },
  },
  set_runenv = {
    sig = "set_runenv(name: string, value: string, ...) → nil",
    desc = "为 xmake run 覆盖设置指定环境变量。",
    params = {
      "name   string  环境变量名。",
      "value  string  覆盖值，传多个时按路径分隔符连接。",
    },
    example = 'set_runenv("QT_QPA_PLATFORM", "windows")',
    notes = {
      "会覆盖原有同名变量；如需追加到 PATH 等变量请用 add_runenvs。",
    },
  },
  set_runtimes = {
    sig = "set_runtimes(runtime: string, ...) → nil",
    desc = "指定 C/C++ 运行时库（MSVC 的 MT/MD/MTd/MDd 或 C++ 标准库）。",
    params = {
      "runtime  string  如 'MD'、'MDd'、'MT'、'MTd'、'c++_static'、'stdc++_shared'。",
    },
    example = 'if is_plat("windows") then\n    set_runtimes(is_mode("debug") and "MDd" or "MD")\nend',
    notes = {
      "Windows 下主程序与所有依赖库的 MD/MT 运行时必须保持一致。",
    },
  },
  set_sdkdir = {
    sig = "set_sdkdir(dir: string) → nil",
    desc = "在自定义 toolchain 中指定 SDK/工具链根目录。",
    params = {
      "dir  string  工具链根目录路径。",
    },
    example = 'toolchain("my-llvm")\n    set_sdkdir("/opt/llvm")\ntoolchain_end()',
    notes = {
      "Xmake 会自动在 sdkdir/bin 下查找编译器与链接器。",
    },
  },
  set_showmenu = {
    sig = "set_showmenu(enabled: boolean) → nil",
    desc = "控制配置菜单中是否显示当前选项（option）。",
    params = {
      "true   在 xmake f --menu 中显示，供用户配置。",
      "false  隐藏该选项，已有配置值不变。",
    },
    example = 'option("logging")\n    set_default(false)\n    set_showmenu(true)\noption_end()',
    notes = {
      "set_default 决定默认值，set_showmenu 只控制可见性。",
      '可用 has_config("logging") 判断日志开关是否开启。',
    },
  },
  set_sourcedir = {
    sig = "set_sourcedir(dir: string) → nil",
    desc = "在 package 中直接指定本地源码目录（跳过远程下载）。",
    params = {
      "dir  string  本地源码目录路径（相对当前脚本目录）。",
    },
    example = 'package("local_lib")\n    set_sourcedir(path.join(os.scriptdir(), "third_party/local_lib"))\npackage_end()',
    notes = {
      "适合把随仓存放的第三方库接入 Xmake 包管理体系。",
    },
  },
  set_sourcekinds = {
    sig = "set_sourcekinds(kind: string, ...) → nil",
    desc = "在自定义 rule 中按语言源码类型匹配文件（如 cc、cxx、as、cu）。",
    params = {
      "kind  string  源码类型标识：'cc'、'cxx'、'mm'、'mxx'、'as' 等。",
    },
    example = 'rule("my.lint")\n    set_sourcekinds("cc", "cxx")\nrule_end()',
    notes = {
      "比 set_extensions 更通用，可一次覆盖 .cpp/.cc/.cxx 等同语言后缀。",
    },
  },
  set_strip = {
    sig = "set_strip(mode: string) → nil",
    desc = "控制链接阶段剥离调试或全部符号以减小产物体积。",
    params = {
      "mode  'debug'（仅剥离调试符号）| 'all'（剥离全部符号）。",
    },
    example = 'if is_mode("release") then\n    set_strip("all")\nend',
    notes = {
      "发布二进制时配合 set_optimize(\"fastest\") 可显著减小文件体积。",
    },
  },
  set_suffixname = {
    sig = "set_suffixname(suffix: string) → nil",
    desc = "为目标产物文件名的基础部分追加后缀（位于扩展名之前）。",
    params = {
      "suffix  string  后缀名，如 '_d'、'_x64'。",
    },
    example = 'if is_mode("debug") then\n    set_suffixname("_d")\nend',
    notes = {
      "例如 target(\"demo\") 在 debug 下将输出 demo_d.dll / libdemo_d.a。",
    },
  },
  set_symbols = {
    sig = "set_symbols(mode: string, ...) → nil",
    desc = "控制调试信息与符号可见性生成。",
    params = {
      "mode  'debug' | 'hidden' | 'edit' | 'embed' | 'none'。",
    },
    example = 'set_symbols("debug")\n-- 发布版隐藏默认导出符号：\nset_symbols("debug", "hidden")',
    notes = {
      "发布版也可开启 debug 符号（MSVC 生成独立 .pdb），便于排查崩溃堆栈。",
    },
  },
  set_targetdir = {
    sig = "set_targetdir(dir: string) → nil",
    desc = "指定最终产物（可执行文件/库）的输出目录。",
    params = {
      "dir  string  输出目录路径，建议包含 $(plat)/$(arch)/$(mode)。",
    },
    example = 'set_targetdir("$(builddir)/$(plat)/$(arch)/$(mode)")',
    notes = {
      "按平台、架构、模式隔离目录可避免切换配置时产物互相覆盖。",
    },
  },
  set_toolchains = {
    sig = "set_toolchains(name: string, ..., opt?: table) → nil",
    desc = "为项目或目标指定使用的工具链（如 msvc、clang、gcc、mingw、llvm）。",
    params = {
      "name  string  工具链名，可指定多个。",
      "opt   table?  可选 {plat = ..., arch = ...}。",
    },
    example = 'set_toolchains("clang")',
    notes = {
      "可用 xmake show -l toolchains 查看所有内置工具链。",
    },
  },
  set_toolset = {
    sig = "set_toolset(kind: string, program: string, ...) → nil",
    desc = "在目标或自定义 toolchain 中覆盖指定类型的工具可执行文件。",
    params = {
      "kind     string  工具种类：'cc'、'cxx'、'ld'、'sh'、'ar'、'as'、'mrc'。",
      "program  string  工具路径或命令名，可带版本或前缀。",
    },
    example = 'set_toolset("cxx", "clang++")\nset_toolset("ld", "clang++")',
    notes = {
      "在目标级可为单个目标切换编译器；在 toolchain 中定义整套工具链映射。",
    },
  },
  set_urls = {
    sig = "set_urls(url: string, ..., opt?: table) → nil",
    desc = "在 package 中覆盖设置源码下载地址列表。",
    params = {
      "url  string  下载地址，支持 $(version) 占位符。",
      "opt  table?  可选 {alias = ..., version = func}。",
    },
    example = 'set_urls("https://github.com/org/pkg/archive/v$(version).tar.gz")',
    notes = {
      "与 add_urls 功能一致，但会覆盖先前设置的 URL（如 set_base 继承来的地址）。",
    },
  },
  set_values = {
    sig = "set_values(name_or_val: any, ...) → nil",
    desc = "在 target 中设置自定义键值；在 option 中限定选项的合法候选值列表。",
    params = {
      "target  (key: string, val: any, ...) 记录目标自定义元数据。",
      "option  (val1: any, val2: any, ...)  设置枚举选项可选值。",
    },
    example = '-- option 中：\nset_values("opengl", "vulkan", "dx12")\n-- target 中：\nset_values("app.assets", "res")',
    notes = {
      "两种作用域的参数含义不同：target 首参是键名，option 全部参数都是可选值。",
    },
  },
  set_version = {
    sig = "set_version(ver: string, opt?: table) → nil",
    desc = "设置项目或目标的版本号（可选构建号模板），可自动注入配置变量。",
    params = {
      "ver  string  语义化版本字符串，如 '1.2.0'。",
      "opt  table?  可选 {build = '%Y%m%d%H%M', soname = true}。",
    },
    example = 'set_version("1.2.0", {build = "%Y%m%d", soname = true})',
    notes = {
      "设置后在 add_configfiles 中可直接使用 ${VERSION} / ${VERSION_MAJOR} 等变量。",
    },
  },
  set_warnings = {
    sig = "set_warnings(level: string, ...) → nil",
    desc = "设置编译器警告等级（跨平台自动映射 -Wall/-Wextra/-Werror 或 /W4 /WX）。",
    params = {
      "level  'none' | 'less' | 'more' | 'all' | 'allextra' | 'everything' | 'error'。",
    },
    example = 'set_warnings("all", "error")',
    notes = {
      "可同时传入等级与 \"error\"（将警告视为错误）。",
    },
  },
  set_xmakever = {
    sig = "set_xmakever(ver: string) → nil",
    desc = "声明当前项目要求的最低 Xmake 版本号。",
    params = {
      "ver  string  最低版本号，如 '2.9.0' 或 '3.0.0'。",
    },
    example = 'set_xmakever("2.9.0")',
    notes = {
      "用户本机 Xmake 低于此版本时会给出明确的升级提示。",
    },
  },
  target = {
    sig = "target(name: string, opt?: table) → nil",
    desc = "声明一个构建目标，后续配置均作用于此目标直至 target_end()。",
    params = {
      "name  string  目标逻辑名（也是 xmake build/run 的参数名）。",
      "opt   table?  可选内联配置表，如 {kind = 'binary', files = 'src/*.cpp'}。",
    },
    example = 'target("app")\n    set_kind("binary")\n    add_files("src/*.cpp")\ntarget_end()',
    notes = {
      "同名 target 多次调用会合并配置；建议显式配对 target_end()。",
    },
  },
  target_end = {
    sig = "target_end() → nil",
    desc = "结束当前 target 定义作用域，后续设置回到外层全局作用域。",
    params = {
      "无参数。",
    },
    example = 'target("app")\n    set_kind("binary")\ntarget_end()',
    notes = {
      "养成写 target_end() 的习惯可避免外层配置误污染最后一个目标。",
    },
  },
  task = {
    sig = "task(name: string) → nil",
    desc = "声明自定义任务或插件命令，可通过 xmake <name> 调用。",
    params = {
      "name  string  任务名称。",
    },
    example = 'task("hello")\n    set_menu({usage = "xmake hello", description = "Hello"})\n    on_run(function() print("Hello") end)\ntask_end()',
    notes = {
      "配合 set_menu 注册命令行参数，on_run 编写执行逻辑，task_end() 结束作用域。",
    },
  },
  task_end = {
    sig = "task_end() → nil",
    desc = "结束当前 task 定义作用域，返回外层作用域。",
    params = {
      "无参数。",
    },
    example = 'task("fmt")\n    on_run(function() os.exec("clang-format -i src/*.cpp") end)\ntask_end()',
    notes = {
      "应与 task() 成对使用。",
    },
  },
  toolchain = {
    sig = "toolchain(name: string) → nil",
    desc = "声明自定义工具链定义（封装 SDK 路径、编译器映射与默认编译标志）。",
    params = {
      "name  string  工具链名称，可通过 xmake f --toolchain=name 选用。",
    },
    example = 'toolchain("my-clang")\n    set_kind("standalone")\n    set_sdkdir("/opt/llvm")\ntoolchain_end()',
    notes = {
      "支持 on_check 检测环境、on_load 动态设置 toolset 与编译标志。",
    },
  },
  toolchain_end = {
    sig = "toolchain_end() → nil",
    desc = "结束当前 toolchain 定义作用域，返回外层作用域。",
    params = {
      "无参数。",
    },
    example = 'toolchain("my-clang")\n    set_toolset("cc", "clang")\ntoolchain_end()',
    notes = {
      "应与 toolchain() 成对使用。",
    },
  },
  try = {
    sig = "try(blocks: table) → any",
    desc = "在脚本域提供 try / catch / finally 结构化异常处理，返回主函数结果。",
    params = {
      "blocks  table  包含主执行函数，以及可选的 catch {} 和 finally {} 块。",
    },
    example = 'local ok = try {\n    function() os.run("git rev-parse HEAD"); return true end,\n    catch { function(err) print(err) end }\n}',
    notes = {
      "若无 catch，发生异常时返回 nil 而不会中断外层脚本。",
    },
  },
  vprint = {
    sig = "vprint(fmt: string, ...) → nil",
    desc = "仅在详细输出模式（xmake -v / --verbose）下打印信息并换行。",
    params = {
      "fmt  string  格式化字符串。",
      "...  any     格式化参数。",
    },
    example = 'vprint("copying %s -> %s", src, dst)',
    notes = {
      "不换行版为 vprintf；诊断模式专用请用 dprint。",
    },
  },
  vprintf = {
    sig = "vprintf(fmt: string, ...) → nil",
    desc = "仅在详细输出模式（xmake -v）下格式化打印文本（不自动换行）。",
    params = {
      "fmt  string  格式化字符串。",
      "...  any     格式化参数。",
    },
    example = 'vprintf("cmd: %s\\n", cmd)',
    notes = {
      "需要自动换行请使用 vprint。",
    },
  },
  wprint = {
    sig = "wprint(fmt: string, ...) → nil",
    desc = "向终端输出带黄色 warning 前缀的警告信息并换行。",
    params = {
      "fmt  string  警告内容格式化字符串。",
      "...  any     格式化参数。",
    },
    example = 'wprint("未找到可选工具 %s，跳过文档生成", "doxygen")',
    notes = {
      "不会中止构建；如需报错中止请使用 raise。",
    },
  },
}
