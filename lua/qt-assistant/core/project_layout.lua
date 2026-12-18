local M = {}
local files = require("qt-assistant.core.file_manager")

function M.valid_name(value)
    return type(value) == "string" and value:match("^[A-Za-z_][A-Za-z0-9_]*$") ~= nil
end

function M.backend(root)
    if files.file_exists(root .. "/cmake/dependencies.cmake")
        and files.file_exists(root .. "/buildscripts/dependencies.lua") then
        return M.preference(root) or "cmake"
    end
    if files.file_exists(root .. "/cmake/dependencies.cmake") then return "cmake" end
    if files.file_exists(root .. "/buildscripts/dependencies.lua") then return "xmake" end
end

function M.has_both(root)
    return files.file_exists(root .. "/CMakeLists.txt") and files.file_exists(root .. "/xmake.lua")
end

function M.build_dir(root, backend)
    if backend == "cmake" and M.has_both(root) then return root .. "/out/cmake" end
    return root .. "/build"
end

local function preference_path(root)
    local key = vim.fs.normalize(vim.uv.fs_realpath(root) or root)
    if vim.fn.has("win32") == 1 then key = key:lower() end
    return vim.fs.joinpath(vim.fn.stdpath("state"), "qt-assistant", "build-systems", vim.fn.sha256(key))
end

local session_backends = {}
function M.select_for_session(root, backend)
    session_backends[vim.fs.normalize(root)] = backend
end

function M.preference(root)
    if not M.has_both(root) then return nil end
    local selected = session_backends[vim.fs.normalize(root)]
    if selected then return selected end
    local path = preference_path(root)
    if vim.fn.filereadable(path) ~= 1 then return nil end
    local value = vim.fn.readfile(path, "", 1)[1]
    if value == "cmake" or value == "xmake" then return value end
end

-- Generate only the missing build files. Never run the project scaffold over user sources.
local function offer_backend(root, current, target, select_backend)
    local name = M.app_name(root)
    local function read(path)
        return table.concat(vim.fn.readfile(root .. "/" .. path), "\n")
    end
    local function unsupported()
        vim.notify(root .. " 仅有 " .. current .. "。自动补齐仅支持单应用 Widgets 模板，请手动添加 " .. target .. " 配置。", vim.log.levels.WARN)
    end
    if not M.valid_name(name) or #M.modules(root) ~= 1
        or not files.file_exists(root .. "/app/src/main.cpp")
        or not files.file_exists(root .. "/app/ui/mainwindow.ui") then return unsupported() end
    local cmake = target == "cmake"
    local standard
    if cmake then
        local app = read("app/xmake.lua")
        if not app:find("qt.widgetapp",1,true) or app:find("add_packages",1,true)
            or app:find("add_deps",1,true) or read("buildscripts/dependencies.lua"):find("add_requires",1,true) then
            return unsupported()
        end
        standard = read("xmake.lua"):match("c%+%+(%d+)") or "17"
    else
        if not read("app/CMakeLists.txt"):find("Widgets",1,true) then return unsupported() end
        standard = read("CMakeLists.txt"):match("CMAKE_CXX_STANDARD%s+(%d+)") or "17"
    end
    local paths = cmake and {"cmake/dependencies.cmake","app/CMakeLists.txt","CMakeLists.txt"}
        or {"buildscripts/dependencies.lua","app/xmake.lua","xmake.lua"}
    for _, rel in ipairs(paths) do
        local path = root .. "/" .. rel
        if vim.uv.fs_lstat(path) or vim.fn.bufloaded(path) == 1 then
            return vim.notify("保留现有文件，请手动补齐配置 " .. path,vim.log.levels.WARN)
        end
    end
    local action = "生成 " .. target .. " 基础配置并切换"
    vim.ui.select({action,"取消"},{
        prompt=root .. " · 新建 " .. table.concat(paths,", ") .. "（不转换测试和自定义规则）",
    },function(choice)
        if choice ~= action then return end
        local created = {}
        local tmp = assert(vim.uv.fs_mkdtemp(vim.fn.tempname() .. "-XXXXXX"))
        local ok, err = pcall(function()
            assert(M.initialize(tmp,name,target,standard,false,false))
            assert(M.register_module(tmp,name,true))
            local content
            if cmake then
                content = ([[file(GLOB app_sources CONFIGURE_DEPENDS src/*.cpp include/*.h ui/*.ui)
add_executable(%s WIN32 ${app_sources})
set_target_properties(%s PROPERTIES AUTOMOC ON AUTOUIC ON AUTORCC ON
    AUTOUIC_SEARCH_PATHS "${CMAKE_CURRENT_SOURCE_DIR}/ui"
    RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin")
target_include_directories(%s PRIVATE include)
target_link_libraries(%s PRIVATE Qt${QT_VERSION_MAJOR}::Widgets)
if(MSVC)
    target_compile_options(%s PRIVATE /utf-8)
endif()
install(TARGETS %s RUNTIME DESTINATION bin)
]]):format(name,name,name,name,name,name)
                assert(M.append(tmp .. "/" .. paths[1], "find_package(QT NAMES Qt6 Qt5 REQUIRED COMPONENTS Widgets)"))
                assert(M.append(tmp .. "/" .. paths[1], "find_package(Qt${QT_VERSION_MAJOR} REQUIRED COMPONENTS Widgets)"))
            else
                content = require("qt-assistant.core.project_manager").generate_xmake_content(
                    "widget_app",name,standard,{build_system="xmake",enable_tests=false})
            end
            vim.fn.mkdir(tmp .. "/app","p")
            assert(vim.fn.writefile(vim.split(content,"\n"),tmp .. "/" .. paths[2]) == 0)
            for _, rel in ipairs(paths) do
                local path = root .. "/" .. rel
                vim.fn.mkdir(vim.fs.dirname(path),"p")
                assert(vim.uv.fs_copyfile(tmp .. "/" .. rel,path,{excl=true}))
                table.insert(created,path)
            end
            if files.file_exists(root .. "/third_party/dependencies.json") then
                require("qt-assistant.core.third_party").sync(root)
            end
        end)
        vim.fn.delete(tmp,"rf")
        if not ok then
            for _,path in ipairs(created) do vim.uv.fs_unlink(path) end
            return vim.notify("创建失败 " .. tostring(err),vim.log.levels.ERROR)
        end
        select_backend(target)
    end)
end

function M.choose_backend(root, callback, requested)
    root = M.project_root(root)
    local function select_backend(backend)
        if backend and backend ~= "cmake" and backend ~= "xmake" then
            return vim.notify("请选择 cmake 或 xmake", vim.log.levels.ERROR)
        end
        if not backend then return end
        if not M.has_both(root) then
            local current = M.backend(root)
            if not current or not files.file_exists(root .. (current == "xmake" and "/xmake.lua" or "/CMakeLists.txt")) then
                return vim.notify("无法识别受管理的 Qt 工程 " .. root, vim.log.levels.WARN)
            end
            if backend == current then
                if callback then callback(current) end
                return
            end
            return offer_backend(root,current,backend,select_backend)
        end
        local path = preference_path(root)
        local ok, result = pcall(function()
            vim.fn.mkdir(vim.fs.dirname(path), "p")
            return vim.fn.writefile({ backend }, path)
        end)
        if not ok or result ~= 0 then
            vim.notify("无法保存工程的构建系统选择。", vim.log.levels.ERROR)
            return
        end
        M.select_for_session(root, nil)
        if callback then callback(backend) end
    end
    if requested and requested ~= "" then return select_backend(requested:lower()) end
    vim.ui.select({ "cmake", "xmake" }, { prompt = "选择当前工程的主构建系统" }, select_backend)
end

function M.prompt_if_ambiguous(root, callback)
    local configured = require("qt-assistant.core.config").get().build_system
    if vim.api.nvim_list_uis()[1] and M.has_both(root) and not M.preference(root)
        and (not configured or configured == "auto") then
        M.choose_backend(root, callback)
        return true
    end
    return false
end

-- app/ is a location. Keep the actual target name for build and dependency commands.
function M.app_name(root)
    local backend = M.backend(root)
    if not backend then return end
    local cmake = backend == "cmake"
    local path = root .. (cmake and "/app/CMakeLists.txt" or "/app/xmake.lua")
    if not files.file_exists(path) then return end
    for _, line in ipairs(vim.fn.readfile(path)) do
        local name = cmake and line:match('^%s*project%s*%(%s*"?([%w_]+)')
            or (cmake and line:match('^%s*add_executable%s*%(%s*"?([%w_]+)'))
            or line:match([[^%s*target%s*%(%s*["']([%w_]+)]])
        if name then return name end
    end
end

function M.target_dir(root, name)
    if name and name == M.app_name(root) then return root .. "/app" end
    return root .. "/modules/" .. name
end

function M.target_for_file(root, path)
    local relative = vim.fs.relpath(root, path)
    if not relative then return end
    relative = relative:gsub("\\", "/")
    if relative:match("^app/") then return M.app_name(root) end
    return relative:match("^modules/([^/]+)/")
end

function M.ui_dir(root)
    local name = M.target_for_file(root, vim.api.nvim_buf_get_name(0)) or M.app_name(root)
    if not name then
        local names = M.modules(root)
        if #names == 1 then name = names[1] end
    end
    return (name and M.target_dir(root, name) or root) .. "/ui"
end

function M.modules(root)
    local backend = M.backend(root)
    if not backend then return {} end
    local manifest = backend == "cmake" and "CMakeLists.txt" or "xmake.lua"
    local names = vim.iter(vim.fn.globpath(root .. "/modules", "*", false, true))
        :filter(function(path) return files.file_exists(path .. "/" .. manifest) end)
        :map(vim.fs.basename):totable()
    local app = M.app_name(root)
    if app then table.insert(names, 1, app) end
    return names
end

function M.choose_module(root, callback)
    local names = M.modules(root)
    if #names == 1 then
        callback(names[1])
    elseif #names > 1 then
        local app = M.app_name(root)
        vim.ui.select(names, { prompt = "选择应用或模块", format_item = function(name)
            return name == app and ("app/ · " .. name) or ("modules/" .. name)
        end }, callback)
    else
        vim.notify("工程没有可管理的模块。", vim.log.levels.ERROR)
    end
end

function M.append(path, line)
    local lines = vim.fn.readfile(path)
    if ("\n" .. table.concat(lines, "\n") .. "\n"):find("\n" .. line .. "\n", 1, true) then return true end
    return vim.fn.writefile(vim.split(line, "\n", { plain = true }), path, "a") == 0
end

function M.project_root(path)
    path = vim.fs.normalize(path)
    if M.backend(path) then return path end
    if vim.fs.basename(path) == "app" and M.backend(vim.fs.dirname(path)) then return vim.fs.dirname(path) end
    for parent in vim.fs.parents(path) do
        if vim.fs.basename(parent) == "modules" or vim.fs.basename(parent) == "app" then
            local root = vim.fs.dirname(parent)
            if root and M.backend(root) then return root end
        end
    end
    return path
end

function M.add_sources(root, module, generated)
    local path = M.target_dir(root, module)
    local cmake = M.backend(root) == "cmake"
    local manifest = path .. (cmake and "/CMakeLists.txt" or "/xmake.lua")
    if cmake and not M.append(manifest, ("set_target_properties(%s PROPERTIES AUTOMOC ON AUTOUIC ON)"):format(module)) then
        return false
    end
    for _, entry in pairs(generated) do
        local relative = entry.full_path and vim.fs.relpath(path, entry.full_path)
        if not relative then return false end
        relative = relative:gsub("\\", "/")
        local line
        if cmake then
            line = ("target_sources(%s PRIVATE %q)"):format(module, relative)
            if relative:match("%.h$") then
                line = line .. ("\ntarget_include_directories(%s PRIVATE %q)"):format(module, vim.fs.dirname(relative))
            elseif relative:match("%.ui$") then
                line = line .. ("\nset_property(TARGET %s APPEND PROPERTY AUTOUIC_SEARCH_PATHS %q)")
                    :format(module, vim.fs.dirname(relative))
            end
        elseif relative:match("%.h$") then
            line = ("target(%q)\n    add_headerfiles(%q)\n    add_files(%q)\n    add_includedirs(%q)")
                :format(module, relative, relative, vim.fs.dirname(relative))
        else
            line = ("target(%q)\n    add_files(%q)"):format(module, relative)
        end
        if not M.append(manifest, line) then return false end
    end
    return true
end

function M.initialize(root, name, backend, standard, with_tests, gtest)
    local cmake = backend == "cmake"
    local dependency = cmake and "cmake/dependencies.cmake" or "buildscripts/dependencies.lua"
    files.ensure_directory_exists(vim.fs.dirname(root .. "/" .. dependency))
    local dependencies = { cmake and "# Project-wide dependency declarations" or "-- Project-wide package requirements" }
    if not cmake and gtest then dependencies[#dependencies + 1] = 'add_requires("gtest")' end
    if vim.fn.writefile(dependencies, root .. "/" .. dependency) ~= 0 then return false end
    local main
    if cmake then
        main = {
            "cmake_minimum_required(VERSION 3.16)",
            ("project(%s VERSION 1.0 LANGUAGES CXX)"):format(name),
            ("set(CMAKE_CXX_STANDARD %s)"):format(standard),
            "include(cmake/dependencies.cmake)",
        }
        if with_tests then vim.list_extend(main, { "include(CTest)", "enable_testing()" }) end
    else
        main = {
            ("set_project(%q)"):format(name),
            'set_version("1.0.0")',
            ('set_languages("c++%s")'):format(standard),
            'add_rules("mode.debug", "mode.release")',
            'includes("buildscripts/dependencies.lua")',
        }
    end
    return vim.fn.writefile(main, root .. (cmake and "/CMakeLists.txt" or "/xmake.lua")) == 0
end

function M.register_module(root, name, app)
    local dir = app and "app" or "modules/" .. name
    if M.backend(root) == "cmake" then
        return M.append(root .. "/CMakeLists.txt", ("add_subdirectory(%s)"):format(dir))
    end
    return M.append(root .. "/xmake.lua", ('includes("%s/xmake.lua")'):format(dir))
end

function M.link(root, module, library)
    local base = M.target_dir(root, module)
    if M.backend(root) == "cmake" then
        return M.append(base .. "/CMakeLists.txt", ("target_link_libraries(%s PRIVATE %s)"):format(module, library))
    end
    return M.append(base .. "/xmake.lua", ("target(%q)\n    add_deps(%q)"):format(module, library))
end

function M.add_dependency(root, module, package, imported_target)
    if not package:match("^[%w_.+-]+$") or not vim.tbl_contains(M.modules(root), module) then return false end
    if M.backend(root) == "cmake" then
        if not imported_target or not imported_target:match("^[%w_.+-]+::[%w_.+-]+$") then return false end
        return M.append(root .. "/cmake/dependencies.cmake", ("find_package(%s CONFIG REQUIRED)"):format(package))
            and M.link(root, module, imported_target)
    end
    return M.append(root .. "/buildscripts/dependencies.lua", ("add_requires(%q)"):format(package))
        and M.append(M.target_dir(root, module) .. "/xmake.lua",
            ("target(%q)\n    add_packages(%q)"):format(module, package))
end

return M
