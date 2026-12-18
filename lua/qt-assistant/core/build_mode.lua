-- Qt Assistant Plugin - Build mode module
-- 构建模式管理：按项目记忆 Debug/Release 选择，构建、运行、调试与部署共用同一模式。

local M = {}

-- Canonical CMake spellings; xmake projects map through M.xmake_mode().
M.modes = { "Debug", "Release", "RelWithDebInfo", "MinSizeRel" }
M.default = "Debug"

local canonical = {
    debug = "Debug",
    release = "Release",
    relwithdebinfo = "RelWithDebInfo",
    releasedbg = "RelWithDebInfo",
    minsizerel = "MinSizeRel",
}

-- xmake -m values for the canonical modes.
local xmake_modes = {
    Debug = "debug",
    Release = "release",
    RelWithDebInfo = "releasedbg",
    MinSizeRel = "minsizerel",
}

local function get_config()
    return require('qt-assistant.core.config').get()
end

local function state_file()
    return vim.fs.joinpath(vim.fn.stdpath("state"), "qt-assistant", "build-modes.json")
end

local function root_key(root)
    local key = vim.fs.normalize(vim.uv.fs_realpath(root) or root)
    if vim.fn.has("win32") == 1 then key = key:lower() end
    return vim.fn.sha256(key)
end

-- 模式按「项目 + 构建系统」分别记忆（双构建项目可给 CMake 和 Xmake 各自的模式）
local function state_key(root)
    local backend = ""
    local ok, build_manager = pcall(require, "qt-assistant.core.build_manager")
    if ok and build_manager.detect_build_system then
        backend = build_manager.detect_build_system(root) or ""
    end
    return root_key(root) .. "|" .. backend
end

local saved -- build-modes.json contents, read once per session

local function load_all()
    if saved then return saved end
    saved = {}
    local path = state_file()
    if vim.fn.filereadable(path) == 1 then
        local ok, data = pcall(vim.fn.json_decode, table.concat(vim.fn.readfile(path), "\n"))
        if ok and type(data) == "table" then saved = data end
    end
    return saved
end

function M.normalize(mode)
    if type(mode) ~= "string" then return nil end
    local name = vim.trim(mode)
    if vim.tbl_contains(M.modes, name) then return name end
    return canonical[name:lower()]
end

function M.get(project_root)
    local root = project_root or get_config().project_root
    return M.normalize(load_all()[state_key(root)]) or M.default
end

-- The xmake -m value matching the project's selected mode.
function M.xmake_mode(project_root)
    return xmake_modes[M.get(project_root)] or "debug"
end

function M.set(project_root, mode)
    local selected = M.normalize(mode)
    if not selected then
        vim.notify("未知构建模式: " .. tostring(mode), vim.log.levels.WARN)
        return false
    end
    local root = project_root or get_config().project_root
    local key = state_key(root)
    local all = load_all()
    if all[key] == selected then return true end
    all[key] = selected
    saved = all
    local file = state_file()
    vim.fn.mkdir(vim.fs.dirname(file), "p")
    if not pcall(vim.fn.writefile, { vim.fn.json_encode(all) }, file) then
        vim.notify("无法保存构建模式选择", vim.log.levels.ERROR)
        return false
    end
    vim.notify("构建模式已切换到 " .. selected, vim.log.levels.INFO)
    if #vim.api.nvim_list_uis() > 0 then
        vim.schedule(function() pcall(vim.cmd, "redrawstatus") end)
    end
    pcall(vim.api.nvim_exec_autocmds, "User", { pattern = "QtBuildModeChanged", modeline = false })
    return true
end

-- Interactive picker; pass a mode name to set it directly (:QtSelectBuildMode Release).
function M.select(project_root, requested)
    local root = project_root or get_config().project_root
    local current = M.get(root)
    if requested then
        M.set(root, requested)
        return
    end
    vim.ui.select(M.modes, {
        prompt = "选择构建模式",
        format_item = function(mode)
            return (mode == current and "* " or "  ") .. mode
        end,
    }, function(choice)
        if not choice or choice == current then return end
        M.set(root, choice)
    end)
end

-- CMakeCache 摘要（Qt 版本 / 编译器 / 架构），按 mtime 缓存避免状态栏重复读盘
local cache_summaries = {}

local function cmake_cache_summary(build_dir)
    if not build_dir then return nil end
    local cache = vim.fs.joinpath(build_dir, "CMakeCache.txt")
    local stat = vim.uv.fs_stat(cache)
    if not stat then return nil end
    local mtime = stat.mtime and stat.mtime.sec or 0
    local hit = cache_summaries[build_dir]
    if hit and hit.mtime == mtime then return hit end
    local summary = { mtime = mtime }
    for _, line in ipairs(vim.fn.readfile(cache)) do
        local key, value = line:match("^([%w_]+):[^=]+=(.*)$")
        if key then
            value = vim.trim(value)
            if not summary.version and key:match("^Qt[56]Core_DIR$") then
                summary.version = value:match("/(%d+%.%d+%.?%d*)/")
            end
            if key == "CMAKE_CXX_COMPILER" and not summary.compiler then
                local base = vim.fs.basename(value)
                summary.compiler = base:match("^cl") and "MSVC"
                    or base:match("^clang") and "Clang"
                    or base:match("^g") and "GCC"
                    or (base ~= "" and base or nil)
            end
            if key == "CMAKE_SIZEOF_VOID_P" and not summary.arch then
                summary.arch = value == "8" and "x64" or (value == "4" and "x86" or nil)
            end
        end
    end
    cache_summaries[build_dir] = summary
    return summary
end

-- Statusline segment, e.g. "Qt 6.8.3 │ CMake │ Debug │ MSVC x64"; empty when the
-- project has no build system. Version/compiler only shown when detectable.
function M.statusline(project_root)
    local ok, build_manager = pcall(require, "qt-assistant.core.build_manager")
    if not ok then return "" end
    local root = project_root or get_config().project_root
    local backend = build_manager.detect_build_system(root)
    if not backend then return "" end
    local labels = { cmake = "CMake", qmake = "qmake", xmake = "Xmake" }
    local segments = {}
    if backend == "cmake" then
        local build_dir = require("qt-assistant.core.project_layout").build_dir(root, backend)
        local summary = cmake_cache_summary(build_dir)
        segments[#segments + 1] = summary and summary.version and ("Qt " .. summary.version) or "Qt"
        segments[#segments + 1] = labels[backend] or backend
        segments[#segments + 1] = M.get(root)
        if summary and summary.compiler then
            segments[#segments + 1] = summary.compiler .. (summary.arch and (" " .. summary.arch) or "")
        end
    else
        segments = { "Qt", labels[backend] or backend, M.get(root) }
    end
    return table.concat(segments, " │ ")
end

return M
