-- Xmake 中文 API 文档：139 个 target:* 构建目标对象方法
return {
  ["target:add"] = {
    sig = "target:add(name: string, value: any, ..., opt?: table) → nil",
    desc = "在脚本回调中向目标追加配置项（如 defines、cxflags、includedirs、files）。",
    params = {
      "name   string  配置名（对应 add_<name> 去掉 add_ 前缀）。",
      "value  any     追加的值，可传多个，末尾可带 {public = true} 等选项表。",
    },
    example = 'target:add("defines", "APP_VERSION=1")\ntarget:add("includedirs", "include", {public = true})',
    notes = {
      "常在 on_load / on_config 回调中动态注入配置；覆盖旧值请用 target:set。",
    },
  },
  ["target:arch"] = {
    sig = "target:arch() → string",
    desc = "返回当前目标的实际构建架构（如 x64、arm64、x86）。",
    params = {
      "返回  string  目标架构名称。",
    },
    example = 'if target:arch() == "x64" then\n    target:add("defines", "ARCH_X64")\nend',
    notes = {
      "若目标通过 set_arch 覆盖了架构，此方法返回覆盖后的值。",
    },
  },
  ["target:artifactfile"] = {
    sig = "target:artifactfile(kind: string) → string?",
    desc = "按产物类型获取目标生成的附加产物文件路径（如 implib、def、pdb）。",
    params = {
      "kind  string  产物类型，如 'implib'、'symbol'。",
    },
    example = 'local implib = target:artifactfile("implib")',
    notes = {
      "主产物路径可直接调用 target:targetfile()。",
    },
  },
  ["target:autogendir"] = {
    sig = "target:autogendir(opt?: table) → string",
    desc = "返回目标自动生成文件（如 MOC/UIC/Proto 产物）的输出目录。",
    params = {
      "opt  table?  可选 {rootonly = true}。",
    },
    example = 'local dir = target:autogendir()\nos.mkdir(dir)',
    notes = {
      "可通过 set_autogendir 自定义，默认位于构建目录的 rules 子目录下。",
    },
  },
  ["target:autogenfile"] = {
    sig = "target:autogenfile(sourcefile: string, opt?: table) → string",
    desc = "根据源文件路径计算对应的自动生成输出文件路径。",
    params = {
      "sourcefile  string  源文件路径。",
      "opt         table?  可选 {filename = ..., rootdir = ...}。",
    },
    example = 'local gen = target:autogenfile(sourcefile, {filename = "moc_" .. path.basename(sourcefile) .. ".cpp"})',
    notes = {
      "自动维护目录层级，避免不同子目录中同名源文件生成产物互相覆盖。",
    },
  },
  ["target:basename"] = {
    sig = "target:basename() → string",
    desc = "返回目标产物文件的基础名称（不含前后缀与扩展名）。",
    params = {
      "返回  string  产物基础名，默认等于 target:name()。",
    },
    example = 'print(target:basename())',
    notes = {
      "若调用过 set_basename，则返回设置后的名称。",
    },
  },
  ["target:bindir"] = {
    sig = "target:bindir() → string",
    desc = "返回目标安装布局下的可执行文件目录（installdir/bin）。",
    params = {
      "返回  string  安装 bin 目录路径。",
    },
    example = 'local bindir = target:bindir()',
    notes = {
      "受 set_installdir 和 set_prefixdir 影响。",
    },
  },
  ["target:cachekey"] = {
    sig = "target:cachekey() → string",
    desc = "返回标识当前目标配置状态的缓存键，用于规则缓存隔离。",
    params = {
      "返回  string  唯一缓存标识字符串。",
    },
    example = 'local key = target:cachekey()',
    notes = {
      "编写自定义缓存或增量检查逻辑时可用于区分不同目标实例。",
    },
  },
  ["target:check_alignof"] = {
    sig = "target:check_alignof(typename: string, opt?: table) → integer?",
    desc = "编译期探测指定类型的内存对齐字节数（alignof）。",
    params = {
      "typename  string  类型名，如 'double'、'void*'。",
      "opt       table?  可选 {includes = ..., configs = ...}。",
    },
    example = 'local align = target:check_alignof("max_align_t", {includes = "stddef.h"})',
    notes = {
      "常在 on_config 阶段使用，并将结果通过 target:set(\"configvar\", ...) 写入配置头。",
    },
  },
  ["target:check_bigendian"] = {
    sig = "target:check_bigendian(opt?: table) → boolean",
    desc = "检测当前目标平台是否为大端字节序（Big-Endian）。",
    params = {
      "opt  table?  可选检测配置表。",
    },
    example = 'if target:check_bigendian() then\n    target:add("defines", "WORDS_BIGENDIAN=1")\nend',
    notes = {
      "支持交叉编译静态探测，无需在目标机上实际运行程序。",
    },
  },
  ["target:check_csnippets"] = {
    sig = "target:check_csnippets(snippets: table, opt?: table) → boolean|string?",
    desc = "在目标的编译配置环境下试编译/试运行 C 代码片段。",
    params = {
      "snippets  table   {name = code} 形式的代码片段表。",
      "opt       table?  可选 {includes, defines, tryrun, output}。",
    },
    example = 'local ok = target:check_csnippets({test = "int main() { return 0; }"})',
    notes = {
      "自动复用当前目标的编译器与标志；tryrun = true 时会尝试运行并可捕获输出。",
    },
  },
  ["target:check_cxxsnippets"] = {
    sig = "target:check_cxxsnippets(snippets: table, opt?: table) → boolean|string?",
    desc = "在目标的编译配置环境下试编译/试运行 C++ 代码片段。",
    params = {
      "snippets  table   {name = code} 形式的 C++ 代码片段表。",
      "opt       table?  可选 {includes, configs, tryrun, output}。",
    },
    example = 'local ok = target:check_cxxsnippets({test = "void f() { auto x = 1; }"}, {configs = {languages = "cxx17"}})',
    notes = {
      "适合在 on_config 中按需探测 C++ 特性或第三方库 API 差异。",
    },
  },
  ["target:check_msnippets"] = {
    sig = "target:check_msnippets(snippets: table, opt?: table) → boolean|string?",
    desc = "在目标配置下试编译 Objective-C 代码片段。",
    params = {
      "snippets  table   {name = code} 形式的 Objective-C 代码表。",
      "opt       table?  可选 {includes, frameworks, tryrun}。",
    },
    example = 'local ok = target:check_msnippets({arc = "@interface A @end"})',
    notes = {
      "主要用于 macOS / iOS 平台特性探测。",
    },
  },
  ["target:check_mxxsnippets"] = {
    sig = "target:check_mxxsnippets(snippets: table, opt?: table) → boolean|string?",
    desc = "在目标配置下试编译 Objective-C++ 代码片段。",
    params = {
      "snippets  table   {name = code} 形式的 Objective-C++ 代码表。",
      "opt       table?  可选 {includes, frameworks, tryrun}。",
    },
    example = 'local ok = target:check_mxxsnippets({test = "int f() { return 0; }"})',
    notes = {
      "主要用于 macOS / iOS 混编 C++ 与 Objective-C 特性探测。",
    },
  },
  ["target:check_sizeof"] = {
    sig = "target:check_sizeof(typename: string, opt?: table) → integer?",
    desc = "编译期探测指定 C/C++ 类型的字节大小（sizeof）。",
    params = {
      "typename  string  类型名，如 'void*'、'long'、'size_t'。",
      "opt       table?  可选 {includes = ..., configs = ...}。",
    },
    example = 'local sz = target:check_sizeof("void*")\ntarget:set("configvar", "SIZEOF_VOID_P", sz)',
    notes = {
      "通过编译器静态诊断探测，兼容交叉编译。",
    },
  },
  ["target:clone"] = {
    sig = "target:clone() → Target",
    desc = "浅拷贝克隆当前目标对象（用于临时修改配置而不污染原目标）。",
    params = {
      "返回  Target  克隆后的新目标实例。",
    },
    example = 'local copy = target:clone()',
    notes = {
      "通常由内部规则或高级插件在派生虚拟构建目标时使用。",
    },
  },
  ["target:compiler"] = {
    sig = "target:compiler(sourcekind: string) → Compiler",
    desc = "获取当前目标指定源码类型的编译器实例对象。",
    params = {
      "sourcekind  string  源码类型，如 'cc'、'cxx'、'as'、'cu'。",
    },
    example = 'local cxx = target:compiler("cxx")\nprint(cxx:program())',
    notes = {
      "可通过返回对象调用 :compflags()、:compile()、:has_flags() 等方法。",
    },
  },
  ["target:configdir"] = {
    sig = "target:configdir() → string?",
    desc = "返回目标由 set_configdir 设置的配置文件生成输出目录。",
    params = {
      "返回  string?  配置输出目录路径。",
    },
    example = 'local dir = target:configdir()',
    notes = {
      "配合 add_configfiles / set_configdir 使用。",
    },
  },
  ["target:configfiles"] = {
    sig = "target:configfiles(outputdir?: string) → string[], table[]",
    desc = "获取目标所有 add_configfiles 模板源路径及对应输出信息列表。",
    params = {
      "outputdir  string?  可选覆盖输出根目录。",
    },
    example = 'local srcfiles, dstfiles = target:configfiles()',
    notes = {
      "返回两个数组：模板源文件列表与对应的目标生成文件路径列表。",
    },
  },
  ["target:data"] = {
    sig = "target:data(name: string) → any",
    desc = "读取此前通过 target:data_set / target:data_add 挂在目标上的临时数据。",
    params = {
      "name  string  自定义数据键名。",
    },
    example = 'local info = target:data("myrule.cache")',
    notes = {
      "用于在同一目标的不同生命周期回调（如 on_load → after_build）之间共享内存数据。",
    },
  },
  ["target:data_add"] = {
    sig = "target:data_add(name: string, data: any) → nil",
    desc = "向目标的临时数据键追加一项（自动以数组形式合并）。",
    params = {
      "name  string  数据键名。",
      "data  any     要追加的数据项。",
    },
    example = 'target:data_add("myrule.outputs", outfile)',
    notes = {
      "配合 target:data(name) 读取；覆盖请用 target:data_set。",
    },
  },
  ["target:data_set"] = {
    sig = "target:data_set(name: string, data: any) → nil",
    desc = "在目标对象上保存自定义临时数据（覆盖同名旧值）。",
    params = {
      "name  string  数据键名。",
      "data  any     任意 Lua 值。",
    },
    example = 'target:data_set("myrule.ready", true)',
    notes = {
      "仅存在于当前构建进程内存中，不会序列化到配置文件。",
    },
  },
  ["target:del"] = {
    sig = "target:del(name: string, ...) → nil",
    desc = "删除目标上的某项配置或移除其中指定条目。",
    params = {
      "name  string  配置名，如 'files'、'defines'、'cxflags'。",
      "...   any     可选待移除的具体值；省略则清空整项配置。",
    },
    example = 'target:del("defines", "OLD_MACRO")',
    notes = {
      "也可使用语义更直观的 target:remove(name, pattern)。",
    },
  },
  ["target:dep"] = {
    sig = "target:dep(name: string) → Target?",
    desc = "按依赖目标名获取当前目标所依赖的子目标对象。",
    params = {
      "name  string  已在 add_deps 中声明的依赖目标名。",
    },
    example = 'local dep = target:dep("common")\nif dep then print(dep:targetfile()) end',
    notes = {
      "使用前务必检查返回值是否为 nil，以防条件依赖未启用。",
    },
  },
  ["target:dependfile"] = {
    sig = "target:dependfile(objectfile?: string) → string",
    desc = "返回指定目标文件（.o/.obj）对应的增量依赖文件（.d）路径。",
    params = {
      "objectfile  string?  目标文件路径；省略时返回目标自身的依赖文件路径。",
    },
    example = 'local depfile = target:dependfile(objectfile)',
    notes = {
      "在自定义编译规则中常配合 depend.load / depend.save 做增量编译判断。",
    },
  },
  ["target:dependfiles"] = {
    sig = "target:dependfiles() → string[]",
    desc = "返回当前目标所有目标文件对应的依赖文件路径列表。",
    params = {
      "返回  string[]  所有 .d 依赖文件路径数组。",
    },
    example = 'local depfiles = target:dependfiles()',
    notes = {
      "与 target:objectfiles() 一一对应。",
    },
  },
  ["target:dependir"] = {
    sig = "target:dependir(opt?: table) → string",
    desc = "返回当前目标存放增量依赖信息的根目录。",
    params = {
      "opt  table?  可选 {rootonly = true}。",
    },
    example = 'local dir = target:dependir()',
    notes = {
      "默认在构建目录 .deps 下按目标名隔离。",
    },
  },
  ["target:deps"] = {
    sig = "target:deps() → table<string, Target>",
    desc = "返回当前目标所有直接依赖目标的字典（键为目标名，值为 Target）。",
    params = {
      "返回  table<string, Target>  直接依赖映射表。",
    },
    example = 'for name, dep in pairs(target:deps()) do\n    print(name, dep:targetfile())\nend',
    notes = {
      "如需按拓扑顺序遍历全部传递依赖，请使用 target:orderdeps()。",
    },
  },
  ["target:extraconf"] = {
    sig = "target:extraconf(name: string, item?: string, key?: string) → any",
    desc = "读取通过 add_*/set_* 附加选项表（如 {public = true, rules = ...}）保存的扩展配置。",
    params = {
      "name  string   配置项名，如 'files'、'rules'、'deps'。",
      "item  string?  具体条目名（如某源文件路径或规则名）。",
      "key   string?  选项表中的具体键名。",
    },
    example = 'local cfg = target:extraconf("rules", "my.rule", "level")',
    notes = {
      "自定义规则接收用户通过 add_rules(\"my.rule\", {level = 2}) 传参的标准方式。",
    },
  },
  ["target:extraconf_from"] = {
    sig = "target:extraconf_from(name: string, source: string) → table?",
    desc = "按配置来源获取某配置项的扩展配置表。",
    params = {
      "name    string  配置名。",
      "source  string  配置来源标识。",
    },
    example = 'local conf = target:extraconf_from("includedirs", "dep::core")',
    notes = {
      "用于细分追踪继承自依赖或包的扩展选项。",
    },
  },
  ["target:extraconf_set"] = {
    sig = "target:extraconf_set(name: string, item: string, key: string, value: any) → nil",
    desc = "在脚本回调中动态写入目标某项配置的扩展属性。",
    params = {
      "name   string  配置名（如 'files'、'rules'）。",
      "item   string  条目名。",
      "key    string  扩展属性键名。",
      "value  any     属性值。",
    },
    example = 'target:extraconf_set("files", "src/a.cpp", "cxflags", "-O3")',
    notes = {
      "可配合 target:extraconf 读取验证。",
    },
  },
  ["target:extrafiles"] = {
    sig = "target:extrafiles(outputdir?: string) → string[], table[]",
    desc = "获取通过 add_extrafiles 添加的额外文件列表及对应安装信息。",
    params = {
      "outputdir  string?  可选输出根目录。",
    },
    example = 'local files = target:extrafiles()',
    notes = {
      "IDE 工程生成器会读取此列表将非编译文件纳入工程目录树。",
    },
  },
  ["target:fileconfig"] = {
    sig = "target:fileconfig(sourcefile: string, opt?: table) → table?",
    desc = "读取单个源文件的专属编译配置（如单独的 cxflags/defines/rules）。",
    params = {
      "sourcefile  string  源文件路径。",
      "opt         table?  可选选项。",
    },
    example = 'local fc = target:fileconfig(sourcefile)\nif fc then print(fc.cxflags) end',
    notes = {
      "对应 add_files(\"a.cpp\", {cxflags = ...}) 或 target:fileconfig_set 写入的配置。",
    },
  },
  ["target:fileconfig_add"] = {
    sig = "target:fileconfig_add(sourcefile: string, info: table, opt?: table) → nil",
    desc = "为单个源文件追加专属配置（合并到已有文件配置中）。",
    params = {
      "sourcefile  string  源文件路径。",
      "info        table   要追加的配置表，如 {cxflags = '-O3'}。",
    },
    example = 'target:fileconfig_add("src/hot.cpp", {cxflags = "-O3"})',
    notes = {
      "如需完全覆盖该文件配置，请使用 target:fileconfig_set。",
    },
  },
  ["target:fileconfig_set"] = {
    sig = "target:fileconfig_set(sourcefile: string, info: table, opt?: table) → nil",
    desc = "为单个源文件设置专属编译配置（覆盖原有文件配置）。",
    params = {
      "sourcefile  string  源文件路径。",
      "info        table   配置表，如 {defines = 'HOT=1', cxflags = '-O3'}。",
    },
    example = 'target:fileconfig_set("src/simd.cpp", {vectorexts = "avx2"})',
    notes = {
      "常在规则的 on_load / on_config 中按文件差异化注入编译选项。",
    },
  },
  ["target:filename"] = {
    sig = "target:filename() → string",
    desc = "返回目标产物的文件名（含前后缀和扩展名，不含目录路径）。",
    params = {
      "返回  string  如 'app.exe'、'libcore.a'、'demo.dll'。",
    },
    example = 'print("output file:", target:filename())',
    notes = {
      "如需完整绝对/相对路径，请调用 target:targetfile()。",
    },
  },
  ["target:filerules"] = {
    sig = "target:filerules(sourcefile: string) → Rule[]",
    desc = "返回绑定到指定源文件的规则实例列表。",
    params = {
      "sourcefile  string  源文件路径。",
    },
    example = 'local rules = target:filerules("ui/main.ui")',
    notes = {
      "用于排查某文件实际由哪些规则接管编译。",
    },
  },
  ["target:fullname"] = {
    sig = "target:fullname() → string",
    desc = "返回包含命名空间前缀的完整目标名（如 ns::app）。",
    params = {
      "返回  string  完整目标名；无命名空间时等同于 target:name()。",
    },
    example = 'print(target:fullname())',
    notes = {
      "在多 namespace 工程中用于唯一标识目标。",
    },
  },
  ["target:get"] = {
    sig = "target:get(name: string, opt?: table) → any",
    desc = "读取目标自身的某项配置值（不含从依赖/包/选项继承的值）。",
    params = {
      "name  string  配置名，如 'defines'、'includedirs'、'kind'、'languages'。",
      "opt   table?  可选 {raw = true} 等选项。",
    },
    example = 'local defs = target:get("defines")\nlocal kind = target:get("kind")',
    notes = {
      "如需同时获取从依赖、包或选项继承的配置，请用 target:get_from(name, \"*\")。",
    },
  },
  ["target:get_from"] = {
    sig = "target:get_from(name: string, sources: string, opt?: table) → any",
    desc = "从指定来源集合获取目标配置（自身、依赖、包、选项、工具链等）。",
    params = {
      "name     string  配置名，如 'includedirs'、'defines'、'links'。",
      "sources  string  来源模式，如 '*'、'dep::*'、'pkg::*'、'opt::*'。",
    },
    example = 'local incdirs = target:get_from("includedirs", "*")',
    notes = {
      "传 '*' 可汇总目标实际编译时生效的全量配置。",
    },
  },
  ["target:get_from_deps"] = {
    sig = "target:get_from_deps(name: string, opt?: table) → any",
    desc = "获取当前目标从所有依赖目标（add_deps）继承来的某项配置。",
    params = {
      "name  string  配置名，如 'includedirs'、'defines'、'links'。",
      "opt   table?  可选 {interface = true}。",
    },
    example = 'local dep_incs = target:get_from_deps("includedirs")',
    notes = {
      "仅包含依赖目标中声明为 public/interface 的配置。",
    },
  },
  ["target:get_from_opts"] = {
    sig = "target:get_from_opts(name: string, opt?: table) → any",
    desc = "获取当前目标从已启用 option（add_options）继承来的配置。",
    params = {
      "name  string  配置名，如 'defines'、'links'。",
    },
    example = 'local opt_defs = target:get_from_opts("defines")',
    notes = {
      "仅汇总当前处于启用状态的选项配置。",
    },
  },
  ["target:get_from_pkgs"] = {
    sig = "target:get_from_pkgs(name: string, opt?: table) → any",
    desc = "获取当前目标从依赖包（add_packages）继承来的某项配置。",
    params = {
      "name  string  配置名，如 'includedirs'、'links'、'syslinks'。",
    },
    example = 'local pkg_links = target:get_from_pkgs("links")',
    notes = {
      "便于规则或部署脚本检查目标所有外部包依赖。",
    },
  },
  ["target:has_cflags"] = {
    sig = "target:has_cflags(flags: string|string[], opt?: table) → boolean",
    desc = "检测当前目标的 C 编译器是否支持指定编译选项。",
    params = {
      "flags  string|string[]  待检测的一个或多个 C 编译标志。",
      "opt    table?           可选检测配置表。",
    },
    example = 'if target:has_cflags("-Wno-unused") then\n    target:add("cflags", "-Wno-unused")\nend',
    notes = {
      "结果会自动缓存，适合在 on_config 中按编译器能力动态开启标志。",
    },
  },
  ["target:has_cfuncs"] = {
    sig = "target:has_cfuncs(funcs: string|string[], opt?: table) → boolean",
    desc = "检测目标环境下指定的 C 函数是否可链接使用。",
    params = {
      "funcs  string|string[]  函数名或数组。",
      "opt    table?           可选 {includes = ..., defines = ...}。",
    },
    example = 'if target:has_cfuncs("clock_gettime", {includes = "time.h"}) then\n    target:add("defines", "HAVE_CLOCK_GETTIME")\nend',
    notes = {
      "常在 on_config 中替代传统 CMake CheckFunctionExists。",
    },
  },
  ["target:has_cincludes"] = {
    sig = "target:has_cincludes(includes: string|string[], opt?: table) → boolean",
    desc = "检测目标环境下指定的 C 头文件是否存在。",
    params = {
      "includes  string|string[]  头文件名或数组。",
      "opt       table?           可选检测参数。",
    },
    example = 'if target:has_cincludes("unistd.h") then\n    target:add("defines", "HAVE_UNISTD_H")\nend',
    notes = {
      "自动结合当前目标的 includedirs 与工具链搜索路径检测。",
    },
  },
  ["target:has_ctypes"] = {
    sig = "target:has_ctypes(types: string|string[], opt?: table) → boolean",
    desc = "检测目标环境下指定的 C 类型是否已定义。",
    params = {
      "types  string|string[]  类型名或数组。",
      "opt    table?           可选 {includes = ...}。",
    },
    example = 'if target:has_ctypes("ssize_t", {includes = "sys/types.h"}) then\n    target:add("defines", "HAVE_SSIZE_T")\nend',
    notes = {
      "检测标准/系统类型时通常需传入对应的 includes。",
    },
  },
  ["target:has_cxxflags"] = {
    sig = "target:has_cxxflags(flags: string|string[], opt?: table) → boolean",
    desc = "检测当前目标的 C++ 编译器是否支持指定编译选项。",
    params = {
      "flags  string|string[]  待检测的 C++ 编译标志。",
      "opt    table?           可选检测配置表。",
    },
    example = 'if target:has_cxxflags("-fcoroutines") then\n    target:add("cxxflags", "-fcoroutines")\nend',
    notes = {
      "检测结果带缓存，避免重复调用编译器。",
    },
  },
  ["target:has_cxxfuncs"] = {
    sig = "target:has_cxxfuncs(funcs: string|string[], opt?: table) → boolean",
    desc = "检测目标环境下指定的 C++ 函数或标准库接口是否可用。",
    params = {
      "funcs  string|string[]  函数名或数组。",
      "opt    table?           可选 {includes = ..., configs = ...}。",
    },
    example = 'if target:has_cxxfuncs("std::to_chars", {includes = "charconv"}) then\n    target:add("defines", "HAVE_TO_CHARS")\nend',
    notes = {
      "可传 configs = {languages = \"cxx17\"} 指定检测标准。",
    },
  },
  ["target:has_cxxincludes"] = {
    sig = "target:has_cxxincludes(includes: string|string[], opt?: table) → boolean",
    desc = "检测目标环境下指定的 C++ 头文件是否可用。",
    params = {
      "includes  string|string[]  C++ 头文件名，如 'filesystem'、'span'。",
      "opt       table?           可选 {configs = ...}。",
    },
    example = 'if target:has_cxxincludes("span", {configs = {languages = "cxx20"}}) then\n    target:add("defines", "HAVE_SPAN")\nend',
    notes = {
      "常用于兼容不同版本的 libstdc++ / libc++ / MSVC STL。",
    },
  },
  ["target:has_cxxtypes"] = {
    sig = "target:has_cxxtypes(types: string|string[], opt?: table) → boolean",
    desc = "检测目标环境下指定的 C++ 类型是否可用。",
    params = {
      "types  string|string[]  类型名，如 'std::optional<int>'。",
      "opt    table?           可选 {includes = ..., configs = ...}。",
    },
    example = 'if target:has_cxxtypes("std::string_view", {includes = "string_view"}) then\n    target:add("defines", "HAVE_SV")\nend',
    notes = {
      "适合在 on_config 中按标准库支持情况切换实现。",
    },
  },
  ["target:has_features"] = {
    sig = "target:has_features(features: string|string[], opt?: table) → boolean",
    desc = "检测目标编译器是否支持指定的 C/C++ 语言特性。",
    params = {
      "features  string|string[]  特性名，如 'cxx_constexpr'、'c_static_assert'。",
      "opt       table?           可选检测参数。",
    },
    example = 'if target:has_features("cxx_constexpr") then\n    target:add("defines", "HAS_CONSTEXPR")\nend',
    notes = {
      "底层复用 compiler:has_features 并结合目标语言标准设置。",
    },
  },
  ["target:has_runtime"] = {
    sig = "target:has_runtime(runtime: string, ...) → boolean",
    desc = "判断当前目标是否使用了指定的 C/C++ 运行时库。",
    params = {
      "runtime  string  运行时名称，如 'MD'、'MT'、'MDd'、'c++_static'。",
    },
    example = 'if target:has_runtime("MT", "MTd") then\n    target:add("defines", "STATIC_CRT")\nend',
    notes = {
      "传入多个值时匹配任一即返回 true。",
    },
  },
  ["target:has_sourcekind"] = {
    sig = "target:has_sourcekind(kind: string, ...) → boolean",
    desc = "判断当前目标是否包含指定语言类型的源文件。",
    params = {
      "kind  string  源码类型，如 'cc'、'cxx'、'cu'、'as'、'mxx'。",
    },
    example = 'if target:has_sourcekind("cxx") then\n    print("contains C++ sources")\nend',
    notes = {
      "常用于自定义规则判断是否需要注入 C++ 专属选项或链接库。",
    },
  },
  ["target:has_tool"] = {
    sig = "target:has_tool(toolkind: string, name: string, ...) → boolean",
    desc = "判断目标的指定工具种类是否匹配某编译器/链接器名称。",
    params = {
      "toolkind  string  工具类型：'cc'、'cxx'、'ld'、'sh'、'ar'。",
      "name      string  工具名称，如 'cl'、'gcc'、'clang'、'lld'。",
    },
    example = 'if target:has_tool("cxx", "cl", "clang_cl") then\n    target:add("cxxflags", "/utf-8")\nend',
    notes = {
      "比直接判断平台更精确，适合按编译器差异注入参数。",
    },
  },
  ["target:headerfiles"] = {
    sig = "target:headerfiles(outputdir?: string, opt?: table) → string[], table[]",
    desc = "获取通过 add_headerfiles 登记的头文件源路径及对应安装路径列表。",
    params = {
      "outputdir  string?  可选安装根目录。",
      "opt        table?   可选 {installonly = true}。",
    },
    example = 'local srcfiles, dstfiles = target:headerfiles()',
    notes = {
      "安装脚本或文档工具可用此方法遍历目标公开头文件。",
    },
  },
  ["target:includedir"] = {
    sig = "target:includedir() → string",
    desc = "返回目标安装布局下的头文件目录（installdir/include）。",
    params = {
      "返回  string  安装 include 目录路径。",
    },
    example = 'local incdir = target:includedir()',
    notes = {
      "受 set_installdir 与 set_prefixdir 影响。",
    },
  },
  ["target:info"] = {
    sig = "target:info() → table",
    desc = "返回目标内部只读元信息表（包含各类配置字典）。",
    params = {
      "返回  table  目标底层配置信息对象。",
    },
    example = 'local info = target:info()',
    notes = {
      "通常优先使用 target:get / target:values，仅在调试或底层扩展时直接访问 info。",
    },
  },
  ["target:installdir"] = {
    sig = "target:installdir(...) → string?",
    desc = "返回目标的安装根目录；传入子路径段时自动拼接。",
    params = {
      "...  string  可选子目录路径段，如 'plugins'。",
    },
    example = 'after_install(function(target)\n    print(target:installdir())\n    os.cp("res/*", target:installdir("share"))\nend)',
    notes = {
      "构建输出路径请用 target:targetdir()，不要与安装目录混淆。",
    },
  },
  ["target:installfiles"] = {
    sig = "target:installfiles(outputdir?: string, opt?: table) → string[], table[]",
    desc = "获取通过 add_installfiles 登记的待安装文件源路径与目标路径列表。",
    params = {
      "outputdir  string?  可选安装根目录。",
      "opt        table?   可选过滤参数。",
    },
    example = 'local srcfiles, dstfiles = target:installfiles()',
    notes = {
      "便于在自定义 on_install / after_install 中查看或处理待安装资源。",
    },
  },
  ["target:is_arch"] = {
    sig = "target:is_arch(arch: string, ...) → boolean",
    desc = "判断当前目标的架构是否匹配给定名称（支持模式匹配）。",
    params = {
      "arch  string  架构名，如 'x64'、'arm64'、'arm.*'，可传多个。",
    },
    example = 'if target:is_arch("x64", "x86_64") then\n    target:add("defines", "X64")\nend',
    notes = {
      "优先于全局 is_arch，能正确感知单目标 set_arch 覆盖。",
    },
  },
  ["target:is_arch64"] = {
    sig = "target:is_arch64() → boolean",
    desc = "判断当前目标是否为 64 位架构。",
    params = {
      "返回  boolean  64 位架构返回 true，否则返回 false。",
    },
    example = 'if target:is_arch64() then\n    target:add("defines", "BIT64=1")\nend',
    notes = {
      "涵盖 x64、x86_64、arm64、riscv64 等常见 64 位架构。",
    },
  },
  ["target:is_binary"] = {
    sig = "target:is_binary() → boolean",
    desc = "判断当前目标是否为可执行程序（kind == 'binary'）。",
    params = {
      "返回  boolean  可执行目标返回 true。",
    },
    example = 'if target:is_binary() then\n    print("exe:", target:targetfile())\nend',
    notes = {
      "规则同时作用于库和可执行程序时常用来区分处理。",
    },
  },
  ["target:is_cross"] = {
    sig = "target:is_cross() → boolean",
    desc = "判断当前目标是否处于交叉编译状态。",
    params = {
      "返回  boolean  交叉编译返回 true。",
    },
    example = 'if not target:is_cross() then\n    os.runv(target:targetfile())\nend',
    notes = {
      "会综合考虑目标自身的 plat/arch 与宿主机环境。",
    },
  },
  ["target:is_default"] = {
    sig = "target:is_default() → boolean",
    desc = "判断当前目标是否会在直接执行 xmake 时默认构建。",
    params = {
      "返回  boolean  默认构建返回 true，set_default(false) 返回 false。",
    },
    example = 'if target:is_default() then print(target:name()) end',
    notes = {
      "与 target:is_enabled() 不同：非默认目标仍可手动构建或被依赖触发。",
    },
  },
  ["target:is_enabled"] = {
    sig = "target:is_enabled() → boolean",
    desc = "判断当前目标是否已启用（未被 set_enabled(false) 禁用）。",
    params = {
      "返回  boolean  启用返回 true。",
    },
    example = 'if target:is_enabled() then print("active") end',
    notes = {
      "被禁用的目标不会参与构建、安装或工程导出。",
    },
  },
  ["target:is_headeronly"] = {
    sig = "target:is_headeronly() → boolean",
    desc = "判断当前目标是否为纯头文件库（kind == 'headeronly'）。",
    params = {
      "返回  boolean  纯头文件目标返回 true。",
    },
    example = 'if target:is_headeronly() then return end',
    notes = {
      "headeronly 目标不产生编译或链接产物，仅传递头文件与配置。",
    },
  },
  ["target:is_library"] = {
    sig = "target:is_library() → boolean",
    desc = "判断当前目标是否为库目标（static、shared 或 headeronly）。",
    params = {
      "返回  boolean  库目标返回 true。",
    },
    example = 'if target:is_library() then\n    print("library:", target:linkname())\nend',
    notes = {
      "如需细分静态/动态库，请使用 target:is_static() 或 target:is_shared()。",
    },
  },
  ["target:is_moduleonly"] = {
    sig = "target:is_moduleonly() → boolean",
    desc = "判断当前目标是否为纯 C++20 模块目标（kind == 'moduleonly'）。",
    params = {
      "返回  boolean  纯模块目标返回 true。",
    },
    example = 'if target:is_moduleonly() then print("C++ module target") end',
    notes = {
      "用于分发仅包含 C++20 模块接口文件（.mpp/.ixx）的目标。",
    },
  },
  ["target:is_object"] = {
    sig = "target:is_object() → boolean",
    desc = "判断当前目标是否为对象库（kind == 'object'，只编译不链接）。",
    params = {
      "返回  boolean  对象库目标返回 true。",
    },
    example = 'if target:is_object() then print(#target:objectfiles()) end',
    notes = {
      "object 目标的 .o/.obj 会直接并入依赖它的上级目标链接。",
    },
  },
  ["target:is_phony"] = {
    sig = "target:is_phony() → boolean",
    desc = "判断当前目标是否为伪目标（kind == 'phony'，无编译产物）。",
    params = {
      "返回  boolean  伪目标返回 true。",
    },
    example = 'if target:is_phony() then return end',
    notes = {
      "phony 目标常用于聚合多个子目标或挂载自定义构建脚本。",
    },
  },
  ["target:is_plat"] = {
    sig = "target:is_plat(plat: string, ...) → boolean",
    desc = "判断当前目标的构建平台是否匹配给定平台名。",
    params = {
      "plat  string  平台名，如 'windows'、'linux'、'macosx'、'mingw'。",
    },
    example = 'if target:is_plat("windows", "mingw") then\n    target:add("syslinks", "user32")\nend',
    notes = {
      "回调中建议优先使用 target:is_plat 而非全局 is_plat，以兼容单目标 set_plat 覆盖。",
    },
  },
  ["target:is_rebuilt"] = {
    sig = "target:is_rebuilt() → boolean",
    desc = "判断本次构建流程中当前目标是否实际重新编译/链接过。",
    params = {
      "返回  boolean  本次已重新构建返回 true，命中缓存跳过返回 false。",
    },
    example = 'after_build(function(target)\n    if target:is_rebuilt() then print("updated!") end\nend)',
    notes = {
      "非常适合在 after_build 中避免对未变动的目标重复执行后处理或拷贝。",
    },
  },
  ["target:is_shared"] = {
    sig = "target:is_shared() → boolean",
    desc = "判断当前目标是否为动态链接库（kind == 'shared'）。",
    params = {
      "返回  boolean  动态库返回 true。",
    },
    example = 'if target:is_shared() then\n    target:add("defines", "BUILDING_DLL")\nend',
    notes = {
      "常用于自动注入 DLL 导出宏或部署动态库文件。",
    },
  },
  ["target:is_static"] = {
    sig = "target:is_static() → boolean",
    desc = "判断当前目标是否为静态库（kind == 'static'）。",
    params = {
      "返回  boolean  静态库返回 true。",
    },
    example = 'if target:is_static() then\n    target:add("defines", "STATIC_BUILD")\nend',
    notes = {
      "动态库判断请使用 target:is_shared()。",
    },
  },
  ["target:kind"] = {
    sig = "target:kind() → string",
    desc = "返回当前目标的产物类型字符串（binary/static/shared/object/phony 等）。",
    params = {
      "返回  string  目标类型名。",
    },
    example = 'print(target:name(), target:kind())',
    notes = {
      "默认由 set_kind 指定；规则中可据此分支处理不同类型目标。",
    },
  },
  ["target:libdir"] = {
    sig = "target:libdir() → string",
    desc = "返回目标安装布局下的库文件目录（installdir/lib）。",
    params = {
      "返回  string  安装 lib 目录路径。",
    },
    example = 'local libdir = target:libdir()',
    notes = {
      "受 set_installdir 和 set_prefixdir 影响。",
    },
  },
  ["target:license"] = {
    sig = "target:license() → string?",
    desc = "返回当前目标由 set_license 声明的许可证名称。",
    params = {
      "返回  string?  许可证字符串，未设置时返回 nil。",
    },
    example = 'local lic = target:license()',
    notes = {
      "用于生成打包元数据或合规清单。",
    },
  },
  ["target:linkargv"] = {
    sig = "target:linkargv(objectfiles?: string[]) → string, string[]",
    desc = "获取链接当前目标所用的链接器程序路径与参数数组。",
    params = {
      "objectfiles  string[]?  可选对象文件列表，默认使用 target:objectfiles()。",
    },
    example = 'local program, argv = target:linkargv()\nprint(program, os.args(argv))',
    notes = {
      "返回 (program, argv)，可直接传给 os.runv 或 batchcmds:vrunv。",
    },
  },
  ["target:linkcmd"] = {
    sig = "target:linkcmd(objectfiles?: string[]) → string",
    desc = "获取拼接好的完整链接命令行字符串（便于日志输出或调试）。",
    params = {
      "objectfiles  string[]?  可选对象文件列表。",
    },
    example = 'print(target:linkcmd())',
    notes = {
      "实际执行外部进程建议优先使用 target:linkargv() 配合 os.runv 避免引号转义问题。",
    },
  },
  ["target:linker"] = {
    sig = "target:linker() → Linker",
    desc = "返回当前目标使用的链接器（或静态库归档器）对象实例。",
    params = {
      "返回  Linker  链接器对象。",
    },
    example = 'local linker = target:linker()\nprint(linker:program())',
    notes = {
      "可通过返回对象查询 linkflags 或执行自定义链接。",
    },
  },
  ["target:linkflags"] = {
    sig = "target:linkflags() → string[]",
    desc = "获取当前目标最终生效的链接器参数列表。",
    params = {
      "返回  string[]  汇总后的链接标志数组。",
    },
    example = 'local flags = target:linkflags()',
    notes = {
      "汇总了目标自身、依赖、包与规则提供的所有链接标志。",
    },
  },
  ["target:linkname"] = {
    sig = "target:linkname() → string",
    desc = "返回其他目标链接当前库时使用的逻辑库名（不含 lib 前缀与后缀）。",
    params = {
      "返回  string  供 -l / add_links 使用的库名。",
    },
    example = 'print("link as:", target:linkname())',
    notes = {
      "例如 libdemo_d.a 的 linkname 通常为 demo_d。",
    },
  },
  ["target:memcache"] = {
    sig = "target:memcache() → MemCache",
    desc = "返回当前目标的内存缓存对象，用于在构建期间缓存耗时计算结果。",
    params = {
      "返回  MemCache  支持 :get(key) / :set(key, val) 的内存缓存对象。",
    },
    example = 'local cache = target:memcache()\nlocal v = cache:get("my_key")',
    notes = {
      "数据仅在单次运行内存中有效，不落盘。",
    },
  },
  ["target:name"] = {
    sig = "target:name() → string",
    desc = "返回当前目标的逻辑名称（即 target(\"...\") 声明的名字）。",
    params = {
      "返回  string  目标逻辑名。",
    },
    example = 'after_build(function(target)\n    print("built:", target:name())\nend)',
    notes = {
      "不受 set_basename / set_filename 影响；含命名空间全名请用 target:fullname()。",
    },
  },
  ["target:name_set"] = {
    sig = "target:name_set(name: string) → nil",
    desc = "动态修改目标对象的逻辑名称（内部/克隆目标场景使用）。",
    params = {
      "name  string  新的目标名称。",
    },
    example = 'local t2 = target:clone()\nt2:name_set("app_copy")',
    notes = {
      "一般只用于克隆出来的派生目标，不要在常规回调中随意改名原目标。",
    },
  },
  ["target:namespace"] = {
    sig = "target:namespace() → string?",
    desc = "返回当前目标所属的命名空间名称（未处于 namespace 中返回 nil）。",
    params = {
      "返回  string?  命名空间名。",
    },
    example = 'local ns = target:namespace()',
    notes = {
      "配合 namespace() 作用域使用。",
    },
  },
  ["target:objectdir"] = {
    sig = "target:objectdir(opt?: table) → string",
    desc = "返回当前目标存放编译中间对象文件（.o / .obj）的目录。",
    params = {
      "opt  table?  可选 {rootonly = true}。",
    },
    example = 'print("objdir:", target:objectdir())',
    notes = {
      "可通过 set_objectdir 自定义。",
    },
  },
  ["target:objectfile"] = {
    sig = "target:objectfile(sourcefile: string) → string",
    desc = "计算指定源文件对应的编译输出对象文件（.o / .obj）路径。",
    params = {
      "sourcefile  string  源文件路径。",
    },
    example = 'local obj = target:objectfile("src/main.cpp")',
    notes = {
      "自定义编译规则中常用来确定输出 .o/.obj 路径并加入 sourcebatch.objectfiles。",
    },
  },
  ["target:objectfiles"] = {
    sig = "target:objectfiles() → string[]",
    desc = "返回当前目标所有待链接对象文件（.o / .obj）路径数组。",
    params = {
      "返回  string[]  对象文件路径列表。",
    },
    example = 'for _, obj in ipairs(target:objectfiles()) do\n    print(obj)\nend',
    notes = {
      "包含目标自身源文件与依赖的 object 目标产生的对象文件。",
    },
  },
  ["target:opt"] = {
    sig = "target:opt(name: string, opt?: table) → Option?",
    desc = "按名称获取绑定到当前目标的指定 option 对象。",
    params = {
      "name  string  选项名（需先通过 add_options 绑定）。",
      "opt   table?  可选参数。",
    },
    example = 'local o = target:opt("logging")\nif o and o:enabled() then print("logging on") end',
    notes = {
      "未绑定或未启用时可能返回 nil，使用前建议判空。",
    },
  },
  ["target:opts"] = {
    sig = "target:opts(opt?: table) → table<string, Option>",
    desc = "返回绑定到当前目标的所有已启用 option 字典。",
    params = {
      "opt  table?  可选参数。",
    },
    example = 'for name, o in pairs(target:opts()) do\n    print(name, o:value())\nend',
    notes = {
      "按顺序遍历请使用 target:orderopts()。",
    },
  },
  ["target:orderdeps"] = {
    sig = "target:orderdeps(opt?: table) → Target[]",
    desc = "按拓扑依赖顺序返回当前目标的所有依赖目标数组（含传递依赖）。",
    params = {
      "opt  table?  可选 {interface = true}。",
    },
    example = 'for _, dep in ipairs(target:orderdeps()) do\n    if dep:is_shared() then os.cp(dep:targetfile(), target:targetdir()) end\nend',
    notes = {
      "部署 DLL/动态库时非常适合用 orderdeps() 一次遍历所有直接和间接依赖。",
    },
  },
  ["target:orderopts"] = {
    sig = "target:orderopts(opt?: table) → Option[]",
    desc = "按确定顺序返回绑定到当前目标的所有 option 数组。",
    params = {
      "opt  table?  可选参数。",
    },
    example = 'for _, o in ipairs(target:orderopts()) do print(o:name()) end',
    notes = {
      "相比 pairs(target:opts()) 顺序稳定可复现。",
    },
  },
  ["target:orderpkgs"] = {
    sig = "target:orderpkgs(opt?: table) → Package[]",
    desc = "按依赖顺序返回当前目标引用的所有依赖包数组。",
    params = {
      "opt  table?  可选参数。",
    },
    example = 'for _, pkg in ipairs(target:orderpkgs()) do\n    print(pkg:name(), pkg:installdir())\nend',
    notes = {
      "适合在 after_build/after_install 中遍历所有第三方包拷贝运行时库。",
    },
  },
  ["target:orderules"] = {
    sig = "target:orderules() → Rule[]",
    desc = "按执行优先级顺序返回应用在当前目标上的所有 rule 数组。",
    params = {
      "返回  Rule[]  已排序规则列表。",
    },
    example = 'for _, r in ipairs(target:orderules()) do print(r:name()) end',
    notes = {
      "遵循规则间通过 add_orders 声明的先后顺序。",
    },
  },
  ["target:packagedir"] = {
    sig = "target:packagedir() → string",
    desc = "返回执行 xmake package 时当前目标的打包输出目录。",
    params = {
      "返回  string  打包输出目录路径。",
    },
    example = 'after_package(function(target)\n    print(target:packagedir())\nend)',
    notes = {
      "常在 after_package 回调中定位生成的包目录。",
    },
  },
  ["target:pcheaderfile"] = {
    sig = "target:pcheaderfile(langkind: string) → string?",
    desc = "获取目标指定语言的预编译头（PCH）源文件路径。",
    params = {
      "langkind  string  语言类型：'c'、'cxx'、'm'、'mxx'。",
    },
    example = 'local pch = target:pcheaderfile("cxx")',
    notes = {
      "对应 set_pcheader / set_pcxxheader 设置的路径。",
    },
  },
  ["target:pcheaderfile_set"] = {
    sig = "target:pcheaderfile_set(langkind: string, headerfile: string) → nil",
    desc = "在脚本回调中动态设置目标的预编译头文件。",
    params = {
      "langkind    string  语言类型：'c'、'cxx'、'm'、'mxx'。",
      "headerfile  string  预编译头文件路径。",
    },
    example = 'target:pcheaderfile_set("cxx", "src/pch.hpp")',
    notes = {
      "适合在规则的 on_load 中自动注入预编译头。",
    },
  },
  ["target:pcoutputfile"] = {
    sig = "target:pcoutputfile(langkind: string) → string?",
    desc = "获取编译生成的预编译头二进制产物路径（.pch / .gch）。",
    params = {
      "langkind  string  语言类型：'c'、'cxx'、'm'、'mxx'。",
    },
    example = 'local pch_out = target:pcoutputfile("cxx")',
    notes = {
      "用于自定义编译规则引用已编译好的预编译头产物。",
    },
  },
  ["target:pkg"] = {
    sig = "target:pkg(name: string, opt?: table) → Package?",
    desc = "按包名获取当前目标引用的指定依赖包对象。",
    params = {
      "name  string  包名或 alias（需先通过 add_packages 添加）。",
      "opt   table?  可选参数。",
    },
    example = 'local pkg = target:pkg("zlib")\nif pkg then print(pkg:installdir()) end',
    notes = {
      "可通过返回对象读取 pkg:installdir()、pkg:get(\"includedirs\")、pkg:version() 等。",
    },
  },
  ["target:pkgconfig"] = {
    sig = "target:pkgconfig(pkgname: string) → table?",
    desc = "获取当前目标引用指定包时的配置选项（如 components、configs）。",
    params = {
      "pkgname  string  包名。",
    },
    example = 'local conf = target:pkgconfig("qt6")',
    notes = {
      "返回与 add_packages 关联的包级配置表。",
    },
  },
  ["target:pkgenvs"] = {
    sig = "target:pkgenvs() → table<string, string>",
    desc = "获取当前目标所有依赖包导出的运行时环境变量集合（如 PATH）。",
    params = {
      "返回  table  环境变量键值对表。",
    },
    example = 'local envs = target:pkgenvs()\nos.runv(target:targetfile(), {}, {envs = envs})',
    notes = {
      "在自定义 on_run 或工具执行时传入 envs 可自动找到依赖包的 DLL。",
    },
  },
  ["target:pkgs"] = {
    sig = "target:pkgs(opt?: table) → table<string, Package>",
    desc = "返回当前目标引用的所有依赖包字典（键为包名，值为 Package）。",
    params = {
      "opt  table?  可选参数。",
    },
    example = 'for name, pkg in pairs(target:pkgs()) do\n    print(name, pkg:version())\nend',
    notes = {
      "按顺序遍历请使用 target:orderpkgs()。",
    },
  },
  ["target:plat"] = {
    sig = "target:plat() → string",
    desc = "返回当前目标的实际构建平台名（如 windows、linux、macosx）。",
    params = {
      "返回  string  目标平台名。",
    },
    example = 'print("plat:", target:plat())',
    notes = {
      "若目标调用过 set_plat 覆写平台，此方法返回覆写后的平台。",
    },
  },
  ["target:platform"] = {
    sig = "target:platform() → Platform",
    desc = "返回当前目标对应的底层 Platform 平台对象实例。",
    params = {
      "返回  Platform  平台对象，可查询平台工具链与格式规则。",
    },
    example = 'local plat = target:platform()\nprint(plat:os())',
    notes = {
      "仅需平台名称字符串时直接调用 target:plat() 即可。",
    },
  },
  ["target:policy"] = {
    sig = "target:policy(name: string) → any",
    desc = "读取作用于当前目标的策略值（若目标未设置则回退到项目全局策略）。",
    params = {
      "name  string  策略名，如 'build.warning'、'build.ccache'。",
    },
    example = 'if target:policy("build.warning") then\n    print("warnings enabled")\nend',
    notes = {
      "对应描述域中的 set_policy(name, value)。",
    },
  },
  ["target:prefixdir"] = {
    sig = "target:prefixdir() → string?",
    desc = "返回目标由 set_prefixdir 设置的安装子前缀目录。",
    params = {
      "返回  string?  子前缀路径。",
    },
    example = 'local prefix = target:prefixdir()',
    notes = {
      "与 target:installdir() 共同决定最终安装路径。",
    },
  },
  ["target:remove"] = {
    sig = "target:remove(name: string, pattern: string, ...) → nil",
    desc = "按 Lua 模式或字面匹配从目标配置中移除指定项。",
    params = {
      "name     string  配置名，如 'cxflags'、'defines'、'files'、'links'。",
      "pattern  string  要移除的值或匹配模式。",
    },
    example = 'target:remove("cxflags", "-Werror")\ntarget:remove("files", "src/old_*.cpp")',
    notes = {
      "在 on_load 回调中清理不兼容的全局标志时非常实用。",
    },
  },
  ["target:rule"] = {
    sig = "target:rule(name: string) → Rule?",
    desc = "按规则名获取应用在当前目标上的指定 rule 对象。",
    params = {
      "name  string  规则名称，如 'qt.widgetapp'、'c++'。",
    },
    example = 'if target:rule("qt.widgetapp") then\n    print("is Qt Widgets app")\nend',
    notes = {
      "可用于检查目标是否启用了某规则并读取规则属性。",
    },
  },
  ["target:rule_add"] = {
    sig = "target:rule_add(r: Rule) → nil",
    desc = "在脚本回调中向目标动态挂载一个已解析的 Rule 对象实例。",
    params = {
      "r  Rule  规则对象实例。",
    },
    example = 'target:rule_add(rule_inst)',
    notes = {
      "常规按名称添加规则请使用 target:add(\"rules\", \"name\")。",
    },
  },
  ["target:rule_enable"] = {
    sig = "target:rule_enable(name: string, enabled: boolean) → nil",
    desc = "在脚本回调中动态启用或禁用目标上的某个规则。",
    params = {
      "name     string   规则名称。",
      "enabled  boolean  true 启用，false 禁用。",
    },
    example = 'target:rule_enable("c++.build.sanitizer", false)',
    notes = {
      "适合在特定平台或模式下条件关闭某个全局规则。",
    },
  },
  ["target:rule_is_enabled"] = {
    sig = "target:rule_is_enabled(name: string) → boolean",
    desc = "判断目标上的某个规则当前是否处于启用状态。",
    params = {
      "name  string  规则名称。",
    },
    example = 'if target:rule_is_enabled("mode.debug") then print("debug rule on") end',
    notes = {
      "对应 target:rule_enable 的状态查询。",
    },
  },
  ["target:rules"] = {
    sig = "target:rules() → table<string, Rule>",
    desc = "返回当前目标已应用的全部规则字典（键为规则名，值为 Rule）。",
    params = {
      "返回  table<string, Rule>  规则映射表。",
    },
    example = 'for name in pairs(target:rules()) do print(name) end',
    notes = {
      "按执行顺序遍历请使用 target:orderules()。",
    },
  },
  ["target:rundir"] = {
    sig = "target:rundir() → string",
    desc = "返回执行 xmake run 时目标的工作目录。",
    params = {
      "返回  string  运行工作目录路径，默认为目标脚本所在目录。",
    },
    example = 'os.execv(target:targetfile(), {}, {curdir = target:rundir()})',
    notes = {
      "由 set_rundir 配置。",
    },
  },
  ["target:runtimes"] = {
    sig = "target:runtimes() → string?",
    desc = "返回当前目标实际使用的 C/C++ 运行时库配置（如 MD、MTd）。",
    params = {
      "返回  string?  运行时库名称。",
    },
    example = 'print("runtimes:", target:runtimes())',
    notes = {
      "判断特定运行时可用更便捷的 target:has_runtime(\"MD\", \"MDd\")。",
    },
  },
  ["target:script"] = {
    sig = "target:script(name: string, generic?: function) → function?",
    desc = "获取目标上注册的指定生命周期回调函数（如 build、run、install）。",
    params = {
      "name     string     回调名，如 'build'、'after_build'、'run'。",
      "generic  function?  未自定义时的默认回退函数。",
    },
    example = 'local fn = target:script("after_build")',
    notes = {
      "多用于插件或包装脚本中转发调用目标原有回调。",
    },
  },
  ["target:scriptdir"] = {
    sig = "target:scriptdir() → string",
    desc = "返回声明当前目标的 xmake.lua 文件所在目录。",
    params = {
      "返回  string  目标脚本目录路径。",
    },
    example = 'local res = path.join(target:scriptdir(), "assets")',
    notes = {
      "子目录工程中比 os.projectdir() 更适合定位目标自带的局部资源。",
    },
  },
  ["target:set"] = {
    sig = "target:set(name: string, value: any, ..., opt?: table) → nil",
    desc = "在脚本回调中覆盖设置目标的某项配置（等价于描述域 set_*）。",
    params = {
      "name   string  配置名，如 'kind'、'targetdir'、'languages'、'optimize'。",
      "value  any     新配置值。",
    },
    example = 'target:set("languages", "cxx20")\ntarget:set("optimize", "fastest")',
    notes = {
      "会替换原有同名配置；追加语义请使用 target:add。",
    },
  },
  ["target:soname"] = {
    sig = "target:soname() → string?",
    desc = "返回动态库（shared）的 SONAME（Linux/macOS 版本化动态库名）。",
    params = {
      "返回  string?  如 'libdemo.so.1'，未开启版本 soname 时返回 nil。",
    },
    example = 'local soname = target:soname()',
    notes = {
      "需在目标上配置 set_version(\"1.2.0\", {soname = true}) 才会生成。",
    },
  },
  ["target:sourcebatches"] = {
    sig = "target:sourcebatches() → table<string, table>",
    desc = "返回按规则分组后的目标源文件批次字典。",
    params = {
      "返回  table  键为规则名（如 'c++.build'），值为含 sourcefiles/objectfiles 的批次表。",
    },
    example = 'for rulename, batch in pairs(target:sourcebatches()) do\n    print(rulename, #batch.sourcefiles)\nend',
    notes = {
      "自定义分析、lint 或代码生成插件常通过此方法遍历全部源文件。",
    },
  },
  ["target:sourcecount"] = {
    sig = "target:sourcecount() → integer",
    desc = "返回当前目标参与构建的源文件总数。",
    params = {
      "返回  integer  源文件数量。",
    },
    example = 'print("files:", target:sourcecount())',
    notes = {
      "统计的是所有 sourcebatches 中实际参与构建的文件总量。",
    },
  },
  ["target:sourcefiles"] = {
    sig = "target:sourcefiles() → string[]",
    desc = "返回当前目标通过 add_files 添加的全部源文件路径数组。",
    params = {
      "返回  string[]  源文件路径列表。",
    },
    example = 'for _, file in ipairs(target:sourcefiles()) do\n    print(file)\nend',
    notes = {
      "已自动剔除 remove_files 排除的文件。",
    },
  },
  ["target:sourceinfo"] = {
    sig = "target:sourceinfo(name: string, item?: string) → table?",
    desc = "查询某项配置的来源追踪信息（来自哪个规则、依赖或包）。",
    params = {
      "name  string   配置项名，如 'defines'、'includedirs'。",
      "item  string?  可选具体配置值。",
    },
    example = 'local src = target:sourceinfo("defines")',
    notes = {
      "排查某个宏或编译标志究竟是谁注入时非常有用。",
    },
  },
  ["target:sourcekind_of"] = {
    sig = "target:sourcekind_of(sourcefile: string) → string?",
    desc = "判断指定源文件对应的语言源码类型（如 cc、cxx、as、cu）。",
    params = {
      "sourcefile  string  源文件路径。",
    },
    example = 'local kind = target:sourcekind_of("src/main.cpp") -- "cxx"',
    notes = {
      "会综合扩展名及目标上的文件级覆盖配置（sourcekind）。",
    },
  },
  ["target:sourcekinds"] = {
    sig = "target:sourcekinds() → string[]",
    desc = "返回当前目标包含的所有语言源码类型数组（去重）。",
    params = {
      "返回  string[]  如 {'cc', 'cxx'}。",
    },
    example = 'print(table.concat(target:sourcekinds(), ", "))',
    notes = {
      "判断单个类型可直接用 target:has_sourcekind(\"cxx\")。",
    },
  },
  ["target:symbolfile"] = {
    sig = "target:symbolfile() → string",
    desc = "返回目标对应的独立调试符号文件路径（如 Windows .pdb / macOS .dSYM）。",
    params = {
      "返回  string  调试符号文件路径。",
    },
    example = 'if os.isfile(target:symbolfile()) then\n    os.cp(target:symbolfile(), distdir)\nend',
    notes = {
      "发布带独立符号存档的版本时非常实用。",
    },
  },
  ["target:targetdir"] = {
    sig = "target:targetdir() → string",
    desc = "返回当前目标最终产物的输出目录。",
    params = {
      "返回  string  目标产物所在目录路径。",
    },
    example = 'after_build(function(target)\n    os.cp("assets/*", target:targetdir())\nend)',
    notes = {
      "由 set_targetdir 配置；部署资源到运行目录时常用。",
    },
  },
  ["target:targetfile"] = {
    sig = "target:targetfile() → string",
    desc = "返回当前目标最终产物的完整文件路径（目录 + 文件名）。",
    params = {
      "返回  string  可执行文件或库文件的完整路径。",
    },
    example = 'after_build(function(target)\n    print("output:", target:targetfile())\nend)',
    notes = {
      "仅获取目录用 target:targetdir()，仅获取文件名用 target:filename()。",
    },
  },
  ["target:targetkind"] = {
    sig = "target:targetkind() → string",
    desc = "返回目标底层链接产物类别（target:kind() 的别名/内部形式）。",
    params = {
      "返回  string  目标类型字符串。",
    },
    example = 'print(target:targetkind())',
    notes = {
      "常规业务脚本中推荐使用更简洁的 target:kind()。",
    },
  },
  ["target:tool"] = {
    sig = "target:tool(toolkind: string) → string?, string?",
    desc = "获取当前目标指定工具种类的可执行路径与规范工具名。",
    params = {
      "toolkind  string  工具种类：'cc'、'cxx'、'ld'、'sh'、'ar'、'mrc'。",
    },
    example = 'local program, toolname = target:tool("cxx")\nprint(program, toolname)',
    notes = {
      "返回两个值：(可执行文件路径, 规范工具名如 'cl'/'gcc'/'clang')。",
    },
  },
  ["target:toolchain"] = {
    sig = "target:toolchain(name: string) → Toolchain?",
    desc = "按名称获取当前目标所使用的指定工具链对象。",
    params = {
      "name  string  工具链名，如 'msvc'、'clang'、'gcc'。",
    },
    example = 'local tc = target:toolchain("msvc")\nif tc then print(tc:config("vs")) end',
    notes = {
      "未启用该工具链时返回 nil。",
    },
  },
  ["target:toolchains"] = {
    sig = "target:toolchains() → Toolchain[]",
    desc = "返回当前目标生效的所有工具链对象数组。",
    params = {
      "返回  Toolchain[]  工具链对象列表。",
    },
    example = 'for _, tc in ipairs(target:toolchains()) do\n    print(tc:name())\nend',
    notes = {
      "可用于查询当前构建所用 SDK 路径与工具链元数据。",
    },
  },
  ["target:toolconfig"] = {
    sig = "target:toolconfig(name: string) → any",
    desc = "读取目标工具链的附加配置项（如 toolset 关联标志）。",
    params = {
      "name  string  工具配置名。",
    },
    example = 'local cfg = target:toolconfig("cxflags")',
    notes = {
      "通常由工具链与编译规则内部协同读取。",
    },
  },
  ["target:type"] = {
    sig = "target:type() → string",
    desc = "返回对象实例类型标识，对 Target 实例恒返回 'target'。",
    params = {
      "返回  string  固定返回 \"target\"。",
    },
    example = 'assert(target:type() == "target")',
    notes = {
      "适合通用辅助函数区分传入对象是 target、option 还是 package。",
    },
  },
  ["target:values"] = {
    sig = "target:values(name: string, sourcefile?: string) → any",
    desc = "读取此前通过 set_values / add_values 保存在目标或单个文件上的自定义值。",
    params = {
      "name        string   自定义键名，如 'app.assets'。",
      "sourcefile  string?  可选源文件路径，读取文件级自定义值。",
    },
    example = 'local assets = target:values("app.assets")',
    notes = {
      "自定义规则与目标配置之间传递结构化参数的标准接口。",
    },
  },
  ["target:values_add"] = {
    sig = "target:values_add(name: string, value: any, ...) → nil",
    desc = "在脚本回调中向目标自定义键追加值。",
    params = {
      "name   string  自定义键名。",
      "value  any     追加的一个或多个值。",
    },
    example = 'target:values_add("app.assets", "res/extra")',
    notes = {
      "对应描述域的 add_values；覆盖请用 target:values_set。",
    },
  },
  ["target:values_set"] = {
    sig = "target:values_set(name: string, value: any, ...) → nil",
    desc = "在脚本回调中覆盖设置目标的自定义键值。",
    params = {
      "name   string  自定义键名。",
      "value  any     新值（可传多个）。",
    },
    example = 'target:values_set("app.channel", "stable")',
    notes = {
      "对应描述域的 set_values；用 target:values(name) 读取。",
    },
  },
  ["target:version"] = {
    sig = "target:version() → string?, string?",
    desc = "返回目标（或继承自项目）的版本号字符串及可选构建号。",
    params = {
      "返回  (version: string?, build: string?)  版本号与构建时间/号。",
    },
    example = 'local ver, build = target:version()\nprint(ver, build)',
    notes = {
      "对应 set_version 设置的值；目标未单独设置时自动继承项目全局版本。",
    },
  },
}
