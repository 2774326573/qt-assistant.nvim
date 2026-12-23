-- 从 xmake_docs 全量中文文档生成独立的 LuaLS (lua_ls) 中文类型与补全库
-- 输出到独立目录（stdpath("data")/qt-assistant/xmake-luals-zh/library），
-- 不会被外部 xmake-luals-addon 更新覆盖，且随 xmake_docs 变更自动刷新。
local M = {}

local xmake_docs = require("qt-assistant.core.xmake_docs")

local RESERVED = {
  ["and"] = true, ["break"] = true, ["do"] = true, ["else"] = true, ["elseif"] = true,
  ["end"] = true, ["false"] = true, ["for"] = true, ["function"] = true, ["goto"] = true,
  ["if"] = true, ["in"] = true, ["local"] = true, ["nil"] = true, ["not"] = true,
  ["or"] = true, ["repeat"] = true, ["return"] = true, ["then"] = true, ["true"] = true,
  ["until"] = true, ["while"] = true,
}

local TYPES_HEADER = [=[---@meta
---Xmake 中文类型定义（由 qt-assistant.nvim 自动生成）

---支持的目标操作系统
---@alias OperationSystem string|"windows"|"linux"|"android"|"macosx"|"ios"|"bsd"

---支持的目标架构
---@alias Architecture string|"x64"|"x86"|"x86_64"|"arm64"|"arm"|"riscv64"

---支持的目标平台
---@alias Platform string|"windows"|"linux"|"macosx"|"mingw"|"msys"|"android"|"iphoneos"|"cross"|"wasm"

---支持的宿主机系统
---@alias Host string|"windows"|"linux"|"macosx"|"bsd"

---支持的构建模式
---@alias CompilationMode string|"debug"|"release"|"releasedbg"|"minsizerel"|"profile"

---支持的目标产物类型
---@alias TargetKind string|"binary"|"static"|"shared"|"object"|"headeronly"|"moduleonly"|"phony"

---支持的 C/C++ 运行时库
---@alias Runtime string|"MD"|"MDd"|"MT"|"MTd"|"c++_static"|"c++_shared"|"stdc++_static"|"stdc++_shared"

---支持的剥离符号模式
---@alias StripMode string|"debug"|"all"

---支持的调试符号模式
---@alias SymbolInfo string|"debug"|"debug,edit"|"debug,embed"|"hidden"|"none"

---支持的警告等级
---@alias WarningLevel string|"none"|"less"|"more"|"all"|"allextra"|"everything"|"error"

---支持的优化等级
---@alias OptimizationLevel string|"none"|"fast"|"faster"|"fastest"|"smallest"|"aggressive"

---支持的语言标准
---@alias LanguageStandard string|"c99"|"c11"|"c17"|"c23"|"clatest"|"gnu11"|"gnu17"|"gnu23"|"gnulatest"|"cxx11"|"cxx14"|"cxx17"|"cxx20"|"cxx23"|"cxx26"|"cxxlatest"|"gnuxx17"|"gnuxx20"|"gnuxx23"|"gnuxx26"|"gnuxxlatest"

---支持的浮点运算模型
---@alias FloatPointModel string|"precise"|"fast"|"strict"|"except"|"noexcept"

---支持的异常模式
---@alias ExceptionType string|"cxx"|"no-cxx"|"objc"|"no-objc"|"none"

---源文件批次信息表（用于 *_files 规则回调）
---@class SourceBatch
---@field sourcekind string 源码语言类型（如 cc/cxx）
---@field rulename string 关联的构建规则名
---@field sourcefiles string[] 本批次源文件路径列表
---@field objectfiles string[] 本批次目标对象文件路径列表
---@field dependfiles string[] 本批次依赖文件路径列表

---批命令构建器（用于 *cmd 回调，兼容构建与工程导出）
---@class BatchCmds
local BatchCmds = {}

---记录显示进度日志
---@param progress number 进度百分比
---@param fmt string 格式化提示
---@param ... any 格式化参数
function BatchCmds:show_progress(progress, fmt, ...) end

---记录执行外部程序命令
---@param program string 可执行程序名或路径
---@param argv? string[] 参数数组
---@param opt? table 可选运行参数
function BatchCmds:vrunv(program, argv, opt) end

---记录编译单个源文件命令
---@param sourcefile string 源文件路径
---@param objectfile string 输出对象文件路径
---@param opt? table 可选编译参数
function BatchCmds:compile(sourcefile, objectfile, opt) end

---记录创建目录命令
---@param dir string 目录路径
function BatchCmds:mkdir(dir) end

---记录复制文件命令
---@param src string 源路径
---@param dst string 目标路径
function BatchCmds:cp(src, dst) end

---登记用于增量判断的依赖文件列表
---@param ... string 依赖文件路径
function BatchCmds:add_depfiles(...) end

---设置增量缓存依赖时间基准
---@param mtime number 时间戳
function BatchCmds:set_depmtime(mtime) end

---设置增量缓存键
---@param depcache string 缓存路径
function BatchCmds:set_depcache(depcache) end

---配置选项对象实例（用于 option 回调）
---@class Option
local Option = {}

---获取当前选项名称
---@return string
function Option:name() end

---读取选项上的某项配置值
---@param key string 配置名
---@return any
function Option:get(key) end

---覆盖设置选项上的某项配置值
---@param key string 配置名
---@param ... any 新配置值
function Option:set(key, ...) end

---向选项追加配置值
---@param key string 配置名
---@param ... any 追加值
function Option:add(key, ...) end

---获取当前选项依赖的子选项对象
---@param name string 依赖选项名
---@return Option?
function Option:dep(name) end

---判断当前选项是否启用
---@return boolean
function Option:enabled() end

---在检测回调中启用或禁用当前选项
---@param enabled boolean true 启用，false 禁用
function Option:enable(enabled) end

---获取当前选项的值
---@return any
function Option:value() end

---依赖包对象实例（用于 package 回调与 target:pkg）
---@class Package
local Package = {}

---获取包名称
---@return string
function Package:name() end

---读取包的配置项
---@param key string 配置名
---@return any
function Package:get(key) end

---覆盖设置包的配置项
---@param key string 配置名
---@param ... any 配置值
function Package:set(key, ...) end

---向包追加配置项（如 links、includedirs、defines）
---@param key string 配置名
---@param ... any 追加值
function Package:add(key, ...) end

---获取包的安装目录（传入子路径段时自动拼接）
---@param ... string 可选子路径
---@return string
function Package:installdir(...) end

---获取包缓存目录
---@return string
function Package:cachedir() end

---获取包版本号对象
---@return any
function Package:version() end

---获取包的目标平台
---@return Platform
function Package:plat() end

---获取包的目标架构
---@return Architecture
function Package:arch() end

---判断包的目标平台是否匹配
---@param ... Platform 平台名
---@return boolean
function Package:is_plat(...) end

---判断包的目标架构是否匹配
---@param ... Architecture 架构名
---@return boolean
function Package:is_arch(...) end

---读取包的自定义配置项值（add_configs 声明）
---@param name string 配置项名
---@return any
function Package:config(name) end

---判断包是否处于调试模式
---@return boolean
function Package:is_debug() end

---在包回调中查找外部系统库
---@param name string 包名（如 pkgconfig::zlib）
---@param opt? table 查找参数
---@return table?
function Package:find_package(name, opt) end

---获取包依赖的其他包对象
---@param name string 依赖包名
---@return Package?
function Package:dep(name) end

---构建规则对象实例
---@class Rule
local Rule = {}

---获取规则名称
---@return string
function Rule:name() end

---工具链对象实例
---@class Toolchain
local Toolchain = {}

---获取工具链名称
---@return string
function Toolchain:name() end

---获取工具链 SDK 根目录
---@return string?
function Toolchain:sdkdir() end

---获取工具链配置值
---@param name string 配置项名
---@return any
function Toolchain:config(name) end

---包组件对象实例（用于 on_component 回调）
---@class Component
local Component = {}

---向组件追加链接库、宏定义或依赖组件
---@param key string 配置名（links/defines/deps 等）
---@param ... any 配置值
function Component:add(key, ...) end
]=]

local function default_dir()
  return vim.fs.normalize(vim.fn.stdpath("data") .. "/qt-assistant/xmake-luals-zh/library")
end

local function sanitize_param_name(raw, idx)
  local name = vim.trim(raw):gsub("%?$", "")
  if name == "..." then
    return "..."
  end
  name = name:gsub("[^%w_]", "_")
  if name == "" or name:match("^%d") or RESERVED[name] then
    name = "arg" .. tostring(idx)
  end
  return name
end

local function sanitize_type(raw)
  if not raw then
    return "any"
  end
  local t = vim.trim(raw)
  if t == "" then
    return "any"
  end
  -- 保留常见 LuaLS 类型语法，过滤中文或过长描述
  if t:match("[\128-\255]") or t:find(" ", 1, true) and not t:find("^fun%(") and not t:find("^table<") then
    return "any"
  end
  return t
end

local function parse_signature(sig)
  local args_str, ret_str = sig:match("%((.*)%)%s*→%s*(.+)$")
  if not args_str then
    return {}, {}, "any"
  end

  local raw_parts = {}
  local depth = 0
  local start = 1
  for i = 1, #args_str do
    local ch = args_str:sub(i, i)
    if ch == "(" or ch == "<" or ch == "{" then
      depth = depth + 1
    elseif ch == ")" or ch == ">" or ch == "}" then
      depth = math.max(0, depth - 1)
    elseif ch == "," and depth == 0 then
      raw_parts[#raw_parts + 1] = vim.trim(args_str:sub(start, i - 1))
      start = i + 1
    end
  end
  local tail = vim.trim(args_str:sub(start))
  if tail ~= "" then
    raw_parts[#raw_parts + 1] = tail
  end

  local fn_args = {}
  local param_tags = {}
  local used = {}
  local has_vararg = false

  for idx, part in ipairs(raw_parts) do
    local lhs, rhs = part:match("^([^:]+):%s*(.+)$")
    local raw_name = lhs and vim.trim(lhs) or part
    local optional = raw_name:sub(-1) == "?"
    local pname = sanitize_param_name(raw_name, idx)
    local ptype = sanitize_type(rhs)
    if pname == "..." then
      has_vararg = true
      param_tags[#param_tags + 1] = "---@param ... " .. ptype
    elseif not has_vararg then
      if used[pname] then
        pname = pname .. "_" .. tostring(idx)
      end
      used[pname] = true
      fn_args[#fn_args + 1] = pname
      param_tags[#param_tags + 1] = string.format("---@param %s%s %s", pname, optional and "?" or "", ptype)
    else
      -- Lua 语法不允许 ... 之后再跟命名参数，归并进 vararg 注释中
      param_tags[#param_tags + 1] = string.format("---可选尾部参数 `%s`: `%s`", pname, ptype)
    end
  end
  if has_vararg then
    fn_args[#fn_args + 1] = "..."
  end

  local ret = vim.trim(ret_str or "any")
  if ret == "nil" or ret == "" then
    ret = "nil"
  elseif ret:match("[\128-\255]") or ret:sub(1, 1) == "(" or ret:sub(1, 1) == "{" then
    ret = "any"
  end
  return fn_args, param_tags, ret
end

local function emit_entry(out, decl_name, doc)
  out[#out + 1] = "---" .. (doc.desc or "")
  if doc.params and #doc.params > 0 then
    out[#out + 1] = "---"
    for _, p in ipairs(doc.params) do
      out[#out + 1] = "--- - " .. p
    end
  end
  if doc.example and doc.example ~= "" then
    out[#out + 1] = "---"
    out[#out + 1] = "---**使用示例**"
    out[#out + 1] = "---```lua"
    for _, line in ipairs(vim.split(doc.example, "\n", { plain = true })) do
      out[#out + 1] = "---" .. line
    end
    out[#out + 1] = "---```"
  end
  if doc.notes and #doc.notes > 0 then
    out[#out + 1] = "---"
    for _, note in ipairs(doc.notes) do
      out[#out + 1] = "---" .. note
    end
  end

  local fn_args, param_tags, ret = parse_signature(doc.sig or "")
  for _, tag in ipairs(param_tags) do
    out[#out + 1] = tag
  end
  if ret and ret ~= "nil" then
    out[#out + 1] = "---@return " .. ret
  else
    out[#out + 1] = "---@return nil"
  end
  out[#out + 1] = string.format("function %s(%s) end", decl_name, table.concat(fn_args, ", "))
  out[#out + 1] = ""
end

local function source_fingerprint()
  local this_file = debug.getinfo(1, "S").source:sub(2)
  local dir = vim.fn.fnamemodify(this_file, ":p:h")
  local files = vim.fn.globpath(dir, "*.lua", false, true)
  table.sort(files)
  local parts = { "v1" }
  for _, f in ipairs(files) do
    local st = vim.uv.fs_stat(f)
    if st then
      parts[#parts + 1] = vim.fn.fnamemodify(f, ":t") .. ":" .. tostring(st.size) .. ":" .. tostring(st.mtime.sec)
    end
  end
  return table.concat(parts, "|")
end

---生成全量中文 LuaLS 类型与文档库到指定目录
---@param dir? string 目标库目录，默认 stdpath("data")/qt-assistant/xmake-luals-zh/library
---@return string dir
function M.generate(dir)
  dir = vim.fs.normalize(dir or default_dir())
  vim.fn.mkdir(dir, "p")

  local docs = xmake_docs.all()
  local names = vim.tbl_keys(docs)
  table.sort(names)

  local globals_out = { "---@meta", "---Xmake 全局与作用域配置 API 中文文档（由 qt-assistant.nvim 自动生成）", "" }
  local target_out = { "---@meta", "---Xmake Target 对象方法中文文档（由 qt-assistant.nvim 自动生成）", "", "---@class Target", "local Target = {}", "" }
  local stdlib_out = {
    "---@meta",
    "---Xmake 脚本库（os/io/path/hash/string/table）中文文档（由 qt-assistant.nvim 自动生成）",
    "",
    "hash = hash or {}",
    "path = path or {}",
    "",
  }

  for _, name in ipairs(names) do
    local doc = docs[name]
    if doc.sig and doc.sig:sub(1, 2) == "$(" then
      -- 内置路径/配置模板变量（如 $(builddir)），不是 Lua 全局函数
    elseif name:match("^target:") then
      local method = name:sub(#"target:" + 1)
      emit_entry(target_out, "Target:" .. method, doc)
    elseif name:match("^[%w_]+%.[%w_]+$") then
      emit_entry(stdlib_out, name, doc)
    elseif name:match("^[%w_]+$") then
      emit_entry(globals_out, name, doc)
    end
  end

  vim.fn.writefile(vim.split(TYPES_HEADER, "\n", { plain = true }), dir .. "/types.lua")
  vim.fn.writefile(globals_out, dir .. "/globals.lua")
  vim.fn.writefile(target_out, dir .. "/target.lua")
  vim.fn.writefile(stdlib_out, dir .. "/stdlib.lua")
  vim.fn.writefile({ source_fingerprint() }, dir .. "/.stamp")
  return dir
end

---确保中文 LuaLS 类型库存在且为最新版本，返回库目录路径
---@param dir? string 可选输出目录
---@return string dir
function M.ensure(dir)
  dir = vim.fs.normalize(dir or default_dir())
  local stamp_file = dir .. "/.stamp"
  local expected = source_fingerprint()
  if vim.fn.filereadable(stamp_file) == 1
    and vim.fn.filereadable(dir .. "/globals.lua") == 1
    and vim.fn.filereadable(dir .. "/target.lua") == 1
    and vim.fn.filereadable(dir .. "/stdlib.lua") == 1
    and vim.fn.filereadable(dir .. "/types.lua") == 1 then
    local current = vim.fn.readfile(stamp_file)[1]
    if current == expected then
      return dir
    end
  end
  return M.generate(dir)
end

return M
