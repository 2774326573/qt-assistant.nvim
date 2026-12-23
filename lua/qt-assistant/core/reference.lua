local M = {}
local notes=require("qt-assistant.core.cmake_notes")
local entries, groups, loaded = {}, {}, {}
local fn = vim.fn

local function add(group,name,description,example,related)
    local item={group=group,name=name,description=description,example=example,related=related}
    if group:match("^CMake") and notes[name] then
        item.description,item.example,item.related=unpack(notes[name])
    end
    groups[group]=groups[group] or {}
    table.insert(groups[group],item)
    entries[group.."/"..name]=item
    return item
end

-- Sample calls are deliberately separate from version-specific CMake help.
local catalog = [=[
Xmake · 目标
includes|加载一个或多个 Xmake 构建脚本。可传入相对脚本路径或包含 xmake.lua 的子目录，用于拆分项目配置。|includes("mk/common.lua")|target add_rules
target|声明目标，后续设置作用于此目标。|target("app")|set_kind add_deps
set_kind|选择产物类型，常用 binary、static、shared。|set_kind("binary")|target set_basename
set_basename|设置产物文件的基本名称，不改变目标标识。|set_basename("Demo")|target set_targetdir
set_targetdir|指定最终产物目录，建议隔离架构和构建模式。|set_targetdir("$(builddir)/$(arch)/$(mode)")|set_objectdir builddir
set_objectdir|指定中间对象文件目录，避免多个目标共用对象。|set_objectdir("$(builddir)/obj/$(targetname)")|set_targetdir
set_default|控制执行 xmake 时是否默认构建该目标。被依赖时仍会构建。|set_default(false)|target add_deps
set_languages|选择 C 或 C++ 语言标准。|set_languages("cxx20")|add_cxflags
add_rules|应用内置或自定义规则。Qt Widgets 工程需要可用的 Qt SDK。|add_rules("qt.widgetapp")|rule add_files
Xmake · 文件与编译
add_files|加入源文件。** 递归匹配子目录，* 只匹配当前层。|add_files("src/**.cpp", "ui/*.ui")|remove_files add_headerfiles
remove_files|从当前源文件集合排除匹配项。|remove_files("src/tests/**.cpp")|add_files
add_headerfiles|登记头文件用于工程展示或安装，包含目录另行设置。|add_headerfiles("include/**.h")|add_includedirs
add_includedirs|添加头文件搜索路径。public 让依赖此目标的目标也继承路径。|add_includedirs("include", {public = true})|add_headerfiles add_deps
add_defines|定义预处理宏。频繁变化的目标级宏会使增量缓存失效。|add_defines("USE_CAMERA=1")|add_cxflags
add_cxflags|同时向 C 和 C++ 编译器传递选项，注意工具链差异。|add_cxflags("/utf-8", {tools = "cl"})|add_cxxflags
add_cxxflags|只向 C++ 编译器传参。|add_cxxflags("-Wall", {tools = "gxx"})|add_cxflags
add_ldflags|为可执行文件链接阶段添加选项。|add_ldflags("/SUBSYSTEM:WINDOWS", {tools = "link"})|add_links
Xmake · 依赖与选项
add_deps|参数为项目内目标名。inherit=false 保留构建顺序依赖，关闭默认的配置继承。|add_deps("common", {inherit = false})|add_links add_requires target
add_links|按名称链接库，不负责下载包或声明内部目标构建顺序。|add_links("foo")|add_linkdirs add_deps
add_linkdirs|添加链接器搜索目录。|add_linkdirs("vendor/lib")|add_links
add_requires|在项目层声明包及可选版本，配置时可能安装依赖。|add_requires("zlib")|add_packages
add_packages|把已声明的包配置应用于当前目标。|add_packages("zlib")|add_requires
option|声明配置项，用 option_end() 结束定义。|option("camera")\n    set_default(true)\noption_end()|get_config has_config
get_config|读取当前配置值，例如模式、架构或自定义选项。|local mode = get_config("mode")|option has_config
has_config|判断配置项是否启用。|if has_config("camera") then add_defines("CAMERA") end|option get_config
Xmake · 规则与回调
on_load|加载目标时执行，参数为目标对象。避免在这里生成每次变化的宏。|on_load(function(t) t:add("defines", "APP") end)|before_build target:add
before_build|构建前执行。脚本中需自行处理生成文件的增量判断。|before_build(function(t) print(t:name()) end)|after_build on_load
after_build|构建完成后执行。即使没有重编译也可能运行。|after_build(function(t) print(t:targetfile()) end)|after_install target:targetfile
after_install|安装后执行，使用实际安装目录处理部署文件。|after_install(function(t) print(t:installdir()) end)|after_build
rule|定义可复用的构建规则，通过 add_rules 使用。|rule("report")\n    after_build(function(t) print(t:name()) end)\nrule_end()|add_rules
task|声明自定义任务。通过 xmake hello 调用。|task("hello")\n    set_menu({usage = "xmake hello", description = "Hello"})\n    on_run(function() print("Hello") end)\ntask_end()|on_run
on_run|定义任务运行逻辑，目标上也可覆盖默认运行行为。|on_run(function() print("running") end)|task
Xmake · 变量与脚本 API
projectdir|项目根目录变量。|add_includedirs("$(projectdir)/include")|builddir os.projectdir
builddir|当前构建目录，可通过 xmake f -o 设置。|set_targetdir("$(builddir)/bin")|projectdir mode
mode|当前模式，如 debug 或 release。|set_targetdir("$(builddir)/$(mode)")|arch plat
arch|目标架构。|add_linkdirs("lib/$(arch)")|plat mode
plat|目标平台。|add_linkdirs("lib/$(plat)/$(arch)")|arch
os.projectdir|返回当前项目根目录。|local root = os.projectdir()|path.join
os.isfile|判断文件是否存在。|if os.isfile("VERSION") then print(io.readfile("VERSION")) end|io.readfile
os.cp|复制文件或目录，可能覆盖目标文件。|os.cp("assets/icon.png", target:targetdir())|path.join
path.join|按平台拼接路径段。|local file = path.join(os.projectdir(), "VERSION")|os.projectdir
io.readfile|读取文本文件内容，建议先判断文件存在。|local text = io.readfile("VERSION")|os.isfile
target:add|在目标回调中追加配置值。|target:add("defines", "APP")|on_load
target:name|返回逻辑目标名。|print(target:name())|target:targetfile
target:targetfile|返回目标产物路径。|print(target:targetfile())|target:targetdir
target:targetdir|返回目标输出目录。|print(target:targetdir())|target:targetfile
Qt · CMake
qt_add_executable|Qt 6 创建可执行目标，负责平台相关处理。先查找 Qt6 Widgets。|qt_add_executable(Demo main.cpp)\ntarget_link_libraries(Demo PRIVATE Qt6::Widgets)|qt_standard_project_setup add_executable
qt_standard_project_setup|Qt 6.3 起提供。放在 find_package 之后、创建目标之前，设置自动处理 MOC、UIC 等默认值。|find_package(Qt6 6.3 REQUIRED COMPONENTS Widgets)\nqt_standard_project_setup()|qt_add_executable
qt_add_qml_module|Qt 6.2 起提供。首参为目标，URI 指定模块名，QML_FILES 列出 QML 文件。|qt_add_qml_module(Demo URI Demo.App VERSION 1.0 QML_FILES Main.qml)|qt_add_executable qt_add_resources
qt_add_resources|将资源编入已有 Qt 6 目标。PREFIX 控制运行时资源前缀。|qt_add_resources(Demo icons PREFIX "/" FILES icon.png)|qt5_add_resources
qt5_add_resources|Qt 5 将 qrc 转为 C++ 源文件列表，再加入目标。|qt5_add_resources(RCC_SOURCES app.qrc)\ntarget_sources(Demo PRIVATE ${RCC_SOURCES})|qt_add_resources
qt5_wrap_ui|Qt 5 调用 uic 生成头文件。启用 AUTOUIC 的项目一般无需手动调用。|qt5_wrap_ui(UI_HEADERS mainwindow.ui)|qt5_wrap_cpp
qt5_wrap_cpp|Qt 5 为包含 Q_OBJECT 的头文件生成 MOC 源文件。|qt5_wrap_cpp(MOC_SOURCES window.h)|qt5_wrap_ui
qt5_add_translation|将已有 .ts 翻译文件编译为 .qm。首参保存生成路径，需先找到 LinguistTools。|find_package(Qt5 REQUIRED COMPONENTS LinguistTools)\nqt5_add_translation(QM_FILES zh_CN.ts)\nadd_custom_target(translations ALL DEPENDS ${QM_FILES})|qt5_create_translation
qt5_create_translation|从源码更新 .ts 再生成 .qm。可能改写翻译源文件，只编译已有翻译时用 qt5_add_translation。|qt5_create_translation(QM_FILES src zh_CN.ts)|qt5_add_translation
qt5_generate_moc|为单个输入文件指定 moc 输出。避免与 AUTOMOC 重复生成。|qt5_generate_moc(window.h ${CMAKE_CURRENT_BINARY_DIR}/moc_window.cpp)|qt5_wrap_cpp
qt5_add_binary_resources|把 qrc 编译为外部 rcc 文件。首参是生成目标名称。|qt5_add_binary_resources(assets app.qrc DESTINATION ${CMAKE_CURRENT_BINARY_DIR}/assets.rcc)|qt5_add_resources
Xmake · 常用项目配置
add_frameworks|使用 Qt 规则时按模块名引入依赖。QtWidgets 用于桌面界面，QtNetwork 用于网络通信。|add_rules("qt.widgetapp")\nadd_frameworks("QtWidgets", "QtNetwork")|add_rules add_packages
add_syslinks|添加系统链接库，通常放在普通依赖库之后。按平台选择库名。|if is_plat("windows") then add_syslinks("user32", "ws2_32") end|add_links is_plat
set_project|设置工程名称。单个构建目标的名称由 target 指定。|set_project("DemoSuite")|target set_version
set_version|设置项目或目标的版本号，建议使用稳定的版本字符串。|set_version("1.2.0")|set_project set_configvar
set_xmakever|声明项目要求的最低 Xmake 版本。|set_xmakever("3.0.0")|set_project
set_runtimes|指定运行时库。MSVC 的 MD 使用动态运行时，MT 使用静态运行时，依赖库要匹配。|if is_plat("windows") then set_runtimes("MD") end|is_plat is_mode
set_optimize|选择优化等级。调试时可关闭优化，发布时按速度或体积选择。|if is_mode("release") then set_optimize("fastest") end|set_symbols is_mode
set_symbols|控制调试符号生成。发布版也可保留符号方便分析崩溃。|set_symbols("debug")|set_optimize
is_mode|判断当前构建模式，参数为一个或多个模式名。|if is_mode("debug") then add_defines("APP_DEBUG") end|get_config is_plat
is_plat|判断目标平台。交叉编译时目标平台可能与宿主不同。|if is_plat("windows") then add_defines("NOMINMAX") end|is_host is_arch
is_arch|判断目标架构，可传多个候选值。|if is_arch("x64", "x86_64") then add_defines("APP_X64") end|is_plat
is_host|判断运行 Xmake 的宿主系统，常用于选择本机工具。|if is_host("windows") then print("Windows host") end|is_plat
set_values|为目标记录自定义键值，或在 option 里列出允许值。两种作用域的参数含义不同。|set_values("app.assets", "res")|target:values option
set_configvar|指定配置文件模板变量。需要与 add_configfiles 配合。|set_configvar("APP_NAME", "Demo")\nadd_configfiles("config.h.in")|add_configfiles
add_configfiles|注册配置文件模板，例如 config.h.in，生成配置头后记得提供包含路径。|set_configdir("$(builddir)/generated")\nadd_configfiles("config.h.in")\nadd_includedirs("$(builddir)/generated")|set_configvar set_configdir
set_configdir|指定配置模板的生成目录。|set_configdir("$(builddir)/generated")|add_configfiles
add_tests|为目标注册测试名称，用 xmake test 运行。|add_tests("smoke")|target set_default
set_policy|设置策略名及其值。具体策略取决于安装版本。|set_policy("build.warning", true)|set_project
rule_end|结束自定义规则，后面的设置回到外层作用域。|rule("report")\n    after_build(function(t) print(t:name()) end)\nrule_end()|rule add_rules
Xmake · 部署与文件
target:installdir|返回当前目标的安装目录。构建输出路径请用 target:targetdir()。|after_install(function(t) print(t:installdir()) end)|target:targetdir after_install
target:dep|按依赖名获取目标对象。先用 add_deps 声明，使用前检查对象是否存在。|local dep = target:dep("common")\nif dep then print(dep:targetfile()) end|add_deps target:targetfile
target:values|读取 set_values 保存的自定义值。|local assets = target:values("app.assets")|set_values
os.exists|判断文件或目录是否存在。只接受普通文件时用 os.isfile。|if os.exists("res") then print("found") end|os.isfile os.isdir
os.isdir|仅当路径指向目录时返回真。|if os.isdir("assets") then print("ready") end|os.exists os.mkdir
os.mkdir|创建目录，支持多级路径。|os.mkdir(path.join(target:targetdir(), "plugins"))|path.join os.isdir
os.raise|抛出构建错误并中止当前操作，适合报告缺失的依赖。|if not os.isfile("config.ini") then os.raise("Missing config.ini") end|os.isfile
os.rm|删除文件或目录。先确认路径属于本次生成的临时产物，避免使用宽泛通配符。|local tmp = path.join(target:targetdir(), "report.tmp")\nif os.isfile(tmp) then os.rm(tmp) end|os.isfile os.mv
os.mv|将源文件移动到目标路径。目标存在时要注意覆盖风险。|os.mv("report.tmp", "report.txt")|os.cp os.rm
os.getenv|读取环境变量，未设置时可能返回 nil。|local qt = os.getenv("QTDIR")\nif qt then print(qt) end|os.isdir
hash.sha256|计算指定文件的摘要，可用于比较两份文件的内容。|if os.isfile(src) and os.isfile(dst) and hash.sha256(src) ~= hash.sha256(dst) then os.cp(src, dst) end|os.isfile os.cp
path.directory|返回路径中的父目录部分，不创建目录。|local dir = path.directory(target:targetfile())|path.filename path.join
path.filename|提取路径末尾的文件名，保留扩展名。|local name = path.filename(target:targetfile())|path.directory
import|在 Xmake 脚本回调内按模块名加载工具。|import("lib.detect.find_tool")\nlocal tool = find_tool("cmake")|on_load
cprint|向终端输出带颜色标记的消息。|cprint("${green}Build complete")|print
table.insert|把一个值追加到表末尾，或通过第二个参数指定插入位置。|local args = {"build"}\ntable.insert(args, "app")|table.join
]=]
local group
for line in catalog:gmatch("[^\n]+") do
    local name,desc,sample,links=line:match("^([^|]+)|([^|]+)|([^|]+)|(.+)$")
    if name then add(group,name,desc,sample:gsub("\\n","\n"),links) else group=line end
end

require("qt-assistant.core.api_index")(add,groups)
require("qt-assistant.core.xmake_docs").apply(groups)

local kinds={command="命令与宏",variable="变量",property="属性",module="模块",policy="策略",genex="生成器表达式"}
-- Prefer the help tree shipped alongside the selected CMake binary.
local executable=fn.exepath("cmake")
local base=fn.fnamemodify(executable,":h:h")
local roots=executable~="" and fn.glob(base.."/share/cmake-*/Help",false,true) or {}
local help=#roots==1 and roots[1] or nil
local function cmake(...)
    if fn.executable("cmake")==0 then return nil end
    local output=fn.systemlist({"cmake",...})
    if vim.v.shell_error==0 then return output end
end
local function load(kind)
    local label="CMake · "..kinds[kind]
    if loaded[kind] then return label end
    local lines
    if kind=="genex" then
        local manual=help and help.."/manual/cmake-generator-expressions.7.rst"
        lines=manual and fn.filereadable(manual)==1 and fn.readfile(manual)
            or cmake("--help-manual","cmake-generator-expressions.7")
        if not lines then return end
        local item
        for _,line in ipairs(lines) do
            local key=line:match("^%.%. genex:: %$<([%w_]+)")
            if key then
                item=entries[label.."/"..key] or add(label,key)
                item.lines=item.lines or {}
            end
            if item then table.insert(item.lines,line) end
        end
    else
        if help then
            local pattern=kind=="property" and "prop_*" or kind
            local paths=fn.glob(help.."/"..pattern.."/*.rst",false,true)
            for _,path in ipairs(paths) do
                local key=fn.fnamemodify(path,":t:r")
                if not entries[label.."/"..key] then
                    local item=add(label,key)
                    item.path=path
                    item.category=kind
                end
            end
        end
        if not groups[label] then lines=cmake("--help-"..kind.."-list") else lines={} end
        if not lines then return end
        for _,key in ipairs(lines) do
            if key~="" and not entries[label.."/"..key] then add(label,key).kind=kind end
        end
    end
    loaded[kind]=true
    return label
end

function M.list(filter)
    local result={}
    for _,kind in ipairs({"command","variable","property","module","policy","genex"}) do
        if not filter or filter=="cmake" or filter==kind then load(kind) end
    end
    for label,items in pairs(groups) do
        if not filter or label:lower():find(filter,1,true)==1 or label=="CMake · "..(kinds[filter] or "") then
            vim.list_extend(result,items)
        end
    end
    table.sort(result,function(a,b) return a.group..a.name < b.group..b.name end)
    return result
end

function M.find(name,system)
    if system~="cmake" then
        for label in pairs(groups) do
            if label:match("^Xmake") and entries[label.."/"..name] then return entries[label.."/"..name] end
        end
        if system=="xmake" then return end
    end
    local lower=name:lower()
    local qt=entries["Qt · CMake/"..lower:gsub("^qt6_","qt_")] or entries["Qt · SDK/"..lower]
    if qt then return qt end
    for _,kind in ipairs({"command","variable","property","module","policy","genex"}) do
        local label=load(kind)
        local item=label and entries[label.."/"..(kind=="command" and name:lower() or name)]
        if not item and label and kind=="variable" then
            local generic=name:gsub("_CXX_","_LANG_"):gsub("_C_","_LANG_")
            item=entries[label.."/"..generic]
            for _,mode in ipairs({"DEBUG","RELEASE","RELWITHDEBINFO","MINSIZEREL"}) do
                if not item then
                    local key=generic:gsub("_"..mode.."$","_CONFIG")
                    item=entries[label.."/"..key]
                end
            end
        end
        if item then return item end
    end
end

local function original_lines(item)
    if item.path then return fn.readfile(item.path) end
    if item.kind then
        return cmake("--help-"..item.kind,item.name) or {"当前 CMake 无法读取该条目。"}
    end
    if item.lines then return item.lines end
    return {item.description,"",item.generated and "接口签名（省略号表示参数待确认）" or "示例",unpack(vim.split(item.example,"\n",{plain=true}))}
end
function M.lines(item)
    local lines=original_lines(item)
    if not item.description or not item.group:match("^CMake") then return lines end
    local out={item.description,"","示例"}
    vim.list_extend(out,vim.split(item.example,"\n",{plain=true}))
    vim.list_extend(out,{"","本机 CMake 手册",""})
    return vim.list_extend(out,lines)
end
return M
