local M = {}
local files = require("qt-assistant.core.file_manager")

function M.valid_name(value)
    return type(value) == "string" and value:match("^[A-Za-z_][A-Za-z0-9_]*$") ~= nil
end

function M.backend(root)
    if files.file_exists(root .. "/cmake/dependencies.cmake") then return "cmake" end
    if files.file_exists(root .. "/buildscripts/dependencies.lua") then return "xmake" end
end

function M.has_both(root)
    return files.file_exists(root .. "/CMakeLists.txt") and files.file_exists(root .. "/xmake.lua")
end

local function preference_path(root)
    local key = vim.fs.normalize(vim.uv.fs_realpath(root) or root)
    if vim.fn.has("win32") == 1 then key = key:lower() end
    return vim.fs.joinpath(vim.fn.stdpath("state"), "qt-assistant", "build-systems", vim.fn.sha256(key))
end

function M.preference(root)
    if not M.has_both(root) then return nil end
    local path = preference_path(root)
    if vim.fn.filereadable(path) ~= 1 then return nil end
    local value = vim.fn.readfile(path, "", 1)[1]
    if value == "cmake" or value == "xmake" then return value end
end

function M.choose_backend(root, callback)
    if not M.has_both(root) then
        vim.notify("仅同时存在 CMakeLists.txt 和 xmake.lua 时需要切换构建系统。")
        return
    end
    vim.ui.select({ "cmake", "xmake" }, { prompt = "选择当前工程的主构建系统" }, function(backend)
        if not backend then return end
        local path = preference_path(root)
        local ok, result = pcall(function()
            vim.fn.mkdir(vim.fs.dirname(path), "p")
            return vim.fn.writefile({ backend }, path)
        end)
        if not ok or result ~= 0 then
            vim.notify("无法保存工程的构建系统选择。", vim.log.levels.ERROR)
            return
        end
        if callback then callback(backend) end
    end)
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

function M.modules(root)
    local backend = M.backend(root)
    if not backend then return {} end
    local manifest = backend == "cmake" and "CMakeLists.txt" or "xmake.lua"
    return vim.iter(vim.fn.globpath(root .. "/modules", "*", false, true))
        :filter(function(path) return files.file_exists(path .. "/" .. manifest) end)
        :map(vim.fs.basename):totable()
end

function M.choose_module(root, callback)
    local names = M.modules(root)
    if #names == 1 then
        callback(names[1])
    elseif #names > 1 then
        vim.ui.select(names, { prompt = "选择所属模块" }, callback)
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
    for parent in vim.fs.parents(path) do
        if vim.fs.basename(parent) == "modules" then
            local root = vim.fs.dirname(parent)
            if root and M.backend(root) then return root end
        end
    end
    return path
end

function M.add_sources(root, module, generated)
    local path = root .. "/modules/" .. module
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

function M.register_module(root, name)
    if M.backend(root) == "cmake" then
        return M.append(root .. "/CMakeLists.txt", ("add_subdirectory(modules/%s)"):format(name))
    end
    return M.append(root .. "/xmake.lua", ('includes("modules/%s/xmake.lua")'):format(name))
end

function M.link(root, module, library)
    local base = root .. "/modules/" .. module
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
        and M.append(root .. "/modules/" .. module .. "/xmake.lua",
            ("target(%q)\n    add_packages(%q)"):format(module, package))
end

return M
