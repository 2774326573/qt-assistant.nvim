-- Qt Assistant Plugin - Build management module
-- 构建管理模块

local M = {}

-- Remember last requested build type for subsequent install/package steps
M._last_build_type = nil
local build_types = {}
local build_mode = require("qt-assistant.core.build_mode")

function M.last_build_type(project_root)
    return build_types[project_root]
end

-- Get configuration
local function get_config()
    return require('qt-assistant.core.config').get()
end

local function project_has_build_file(project_root, kind)
    if kind == "cmake" then
        return vim.fn.filereadable(project_root .. "/CMakeLists.txt") == 1
    elseif kind == "qmake" then
        return vim.fn.glob(project_root .. "/*.pro") ~= ""
    elseif kind == "xmake" then
        return vim.fn.filereadable(project_root .. "/xmake.lua") == 1
    end
    return false
end

local function configured_build_system(project_root)
    local prefer = get_config().build_system
    if prefer and project_has_build_file(project_root, prefer) then
        return prefer
    end
end

-- Detect build system.
-- Auto order preserves existing projects: CMake, then qmake, then xmake.
-- config.build_system = "cmake"|"qmake"|"xmake" forces that system when its file exists.
function M.detect_build_system(project_root)
    project_root = project_root or get_config().project_root

    local configured = configured_build_system(project_root)
    if configured then
        return configured
    end
    local selected = require("qt-assistant.core.project_layout").preference(project_root)
    if selected and project_has_build_file(project_root, selected) then
        return selected
    end

    if project_has_build_file(project_root, "cmake") then
        return "cmake"
    elseif project_has_build_file(project_root, "qmake") then
        return "qmake"
    elseif project_has_build_file(project_root, "xmake") then
        return "xmake"
    end

    return nil
end

function M.select_build_system(callback)
    local root = get_config().project_root
    if configured_build_system(root) or not project_has_build_file(root, 'cmake')
        or not project_has_build_file(root, 'xmake') then
        return callback()
    end

    vim.ui.select({ 'CMake', 'xmake' }, { prompt = 'Select build system:' }, function(choice)
        if not choice or get_config().project_root ~= root then return end
        require("qt-assistant.core.project_layout").select_for_session(root, choice:lower())
        callback()
    end)
end

function M.xmake_mode(build_type)
    local s = tostring(build_type or "Debug"):lower()
    if s == "relwithdebinfo" or s == "releasedbg" then
        return "releasedbg"
    elseif s == "minsizerel" then
        return "minsizerel"
    elseif s:find("release", 1, true) and not s:find("debug", 1, true) then
        return "release"
    end
    return "debug"
end

function M.xmake_build_argv(xmake_path, project_root)
    return { xmake_path, "-P", project_root, "-y" }
end

function M.xmake_clean_argv(xmake_path, project_root)
    return { xmake_path, "clean", "-P", project_root, "-y" }
end

function M.xmake_install_argv(xmake_path, project_root, prefix)
    local cmd = { xmake_path, "install", "-P", project_root, "-y" }
    if prefix and prefix ~= "" then
        table.insert(cmd, "-o")
        table.insert(cmd, prefix)
    end
    return cmd
end

function M.xmake_run_argv(xmake_path, project_root)
    local args = { xmake_path, "run", "-P", project_root, "-y" }
    local last = M._last_xmake
    if last and last.root == project_root and last.run_target then
        table.insert(args, last.run_target)
    end
    return args
end

function M.xmake_config_argv(xmake_path, project_root, mode)
    return { xmake_path, "f", "-m", mode, "-P", project_root, "-y" }
end

function M.cmake_clean_argv(cmake_path, build_dir)
    return { cmake_path, "--build", build_dir, "--target", "clean" }
end

function M.build_project(build_type, opts)
    opts = opts or {}
    local project_root = opts.project_root or get_config().project_root
    build_type = build_mode.normalize(build_type) or build_mode.get(project_root)
    local layout = require("qt-assistant.core.project_layout")
    if not opts.build_system and layout.prompt_if_ambiguous(project_root, function()
        M.build_project(build_type, vim.tbl_extend("force", opts, { project_root = project_root }))
    end) then
        return true
    end

    vim.schedule(function()
        if opts.can_start and not opts.can_start() then
            if opts.on_failure then opts.on_failure(-1) end
            return
        end
        local build_system = opts.build_system or M.detect_build_system(project_root)
        if not build_system or not project_has_build_file(project_root, build_system) then
            vim.notify("❌ No build system detected (CMakeLists.txt, *.pro, or xmake.lua)", vim.log.levels.ERROR)
            if opts.on_failure then opts.on_failure(-1) end
            return
        end
        M._last_build_type = build_type
        build_types[project_root] = build_type
        local build_dir = layout.build_dir(project_root, build_system)
        local file_manager = require("qt-assistant.core.file_manager")
        local success, error_msg = file_manager.ensure_directory_exists(build_dir)
        if not success then
            vim.notify("❌ Failed to create build directory: " .. error_msg, vim.log.levels.ERROR)
            if opts.on_failure then opts.on_failure(-1) end
            return
        end
        vim.notify("🔨 Building Qt project (" .. build_system .. ")...", vim.log.levels.INFO)
        if build_system == "cmake" then
            M.build_with_cmake_async(project_root, build_dir, build_type, opts)
        elseif build_system == "qmake" then
            M.build_with_qmake_async(project_root, build_dir, opts)
        elseif build_system == "xmake" then
            M.build_with_xmake_async(project_root, build_type, opts)
        end
    end)
    return true
end

local function ensure_dir(path)
    local file_manager = require('qt-assistant.core.file_manager')
    local ok, err = file_manager.ensure_directory_exists(path)
    return ok, err
end

local function get_export_root(project_root)
    local cfg = get_config()
    local dir = (cfg.export and cfg.export.dir) or 'export'
    local project_name = vim.fn.fnamemodify(project_root, ":t")
    return project_root .. "/" .. dir .. "/" .. project_name
end

local function cmake_qt_bin(build)
    local cache = build .. "/CMakeCache.txt"
    if vim.fn.has("win32") == 0 or vim.fn.filereadable(cache) ~= 1 then return end
    for _, line in ipairs(vim.fn.readfile(cache)) do
        local prefix = line:match("^Qt[56]Core_DIR:[^=]+=(.+)/lib/cmake/Qt[56]Core/?$")
        if prefix and vim.fn.isdirectory(prefix .. "/bin") == 1 then return prefix .. "/bin" end
    end
end

local function run_qt_deploy_if_available(target_path, build_type, deployment, qt_bin)
    local system = require('qt-assistant.core.system')
    local cfg = get_config()
    if not (cfg.export and cfg.export.deploy_qt) then
        return true
    end

    local os_type = system.get_os()

    if os_type == 'windows' then
        local function normalize_glob_path(p)
            return tostring(p or ''):gsub('\\', '/')
        end

        local function safe_isdir(p)
            return p and p ~= '' and vim.fn.isdirectory(p) == 1
        end

        local function is_debug_build(bt)
            local s = tostring(bt or ''):lower()
            return s == 'debug' or s:find('debug', 1, true) ~= nil
        end

        local function fallback_copy_adjacent_dlls(export_exe_path, bt)
            local file_manager = require('qt-assistant.core.file_manager')
            local project_root = get_config().project_root
            local build_root = require("qt-assistant.core.project_layout").build_dir(project_root, M.detect_build_system(project_root))

            local export_bin = vim.fn.fnamemodify(export_exe_path, ':h')
            if not export_bin or export_bin == '' then
                return false, 'invalid export bin dir'
            end

            local config_name = is_debug_build(bt) and 'Debug' or 'Release'
            -- Common CMake layouts (VS multi-config, Ninja multi-config, custom)
            local candidates = {
                build_root .. '/bin/' .. config_name,
                build_root .. '/bin',
                build_root .. '/' .. config_name .. '/bin',
                build_root .. '/' .. config_name,
                -- Some users configure runtime output under build/bin/<cfg>/<arch>/...
                build_root .. '/bin/' .. config_name .. '/x64',
                build_root .. '/bin/' .. config_name .. '/Win32',
            }

            local copied = 0
            local searched = 0
            local seen_src = {}

            for _, dir in ipairs(candidates) do
                if safe_isdir(dir) then
                    searched = searched + 1
                    local dlls = vim.fn.glob(normalize_glob_path(dir) .. '/*.dll', false, true)
                    if type(dlls) == 'table' and #dlls > 0 then
                        for _, src in ipairs(dlls) do
                            local src_key = normalize_glob_path(src):lower()
                            if not seen_src[src_key] then
                                seen_src[src_key] = true
                                local name = vim.fn.fnamemodify(src, ':t')
                                local dst = export_bin .. '/' .. name
                                if not file_manager.file_exists(dst) then
                                    local ok = file_manager.copy_file(src, dst)
                                    if ok then
                                        copied = copied + 1
                                    end
                                end
                            end
                        end
                    end
                end
            end

            if copied > 0 then
                vim.notify('🧩 Fallback: copied ' .. tostring(copied) .. ' DLL(s) into export/bin', vim.log.levels.WARN)
                return true
            end

            if searched == 0 then
                return false, 'no candidate build bin directories found'
            end
            return false, 'no DLLs found in build bin directories'
        end

        local windeployqt = deployment and deployment.tool
            or (qt_bin and vim.fn.executable(qt_bin .. "/windeployqt.exe") == 1 and qt_bin .. "/windeployqt.exe")
            or system.find_qt_tool('windeployqt')
        if not windeployqt then
            vim.notify("⚠️  windeployqt not found; skip Qt DLL deployment", vim.log.levels.WARN)
            return false
        end

        local function normalize_slash(p)
            return tostring(p or ''):gsub('\\', '/')
        end

        local function normalize_os_path(p)
            if not p or p == '' then
                return p
            end
            return system.normalize_path(p)
        end

        local function derive_vcpkg_bins_from_tool(tool_path)
            local norm = normalize_slash(tool_path)
            -- vcpkg Qt layout: <VCPKG_ROOT>/installed/<triplet>/tools/<port>/bin/windeployqt.exe
            local installed_triplet = norm:match('^(.*)/tools/')
            if not installed_triplet then
                return nil
            end
            if not installed_triplet:match('/installed/[^/]+$') then
                return nil
            end
            return normalize_os_path(installed_triplet .. '/bin'), normalize_os_path(installed_triplet .. '/debug/bin')
        end

        local function prepend_path(existing, paths)
            local sep = ';'
            local parts = {}
            local seen = {}
            for _, p in ipairs(paths or {}) do
                if p and p ~= '' then
                    local key = normalize_slash(p):lower()
                    if not seen[key] then
                        seen[key] = true
                        table.insert(parts, p)
                    end
                end
            end
            if existing and existing ~= '' then
                table.insert(parts, existing)
            end
            return table.concat(parts, sep)
        end

        local debug_build = is_debug_build(build_type or M._last_build_type)
        local extra_paths = {}
        local windeployqt_dir = normalize_os_path(vim.fn.fnamemodify(windeployqt, ':h'))
        if windeployqt_dir and windeployqt_dir ~= '' then
            table.insert(extra_paths, windeployqt_dir)
        end

        local vcpkg_release_bin, vcpkg_debug_bin = derive_vcpkg_bins_from_tool(windeployqt)
        if vcpkg_release_bin and vcpkg_debug_bin then
            -- Ensure windeployqt can load Qt DLLs and can discover the right Qt runtime.
            -- Prefer debug/bin for Debug builds, but keep both as fallback.
            if debug_build then
                table.insert(extra_paths, vcpkg_debug_bin)
                table.insert(extra_paths, vcpkg_release_bin)
            else
                table.insert(extra_paths, vcpkg_release_bin)
                table.insert(extra_paths, vcpkg_debug_bin)
            end
            vim.notify('ℹ️  Detected vcpkg Qt; extending PATH for windeployqt', vim.log.levels.INFO)
        end

        local args = { windeployqt, '--no-translations' }
        if debug_build then
            table.insert(args, '--debug')
        else
            table.insert(args, '--release')
        end
        if cfg.export.deploy_compiler_runtime then
            table.insert(args, '--compiler-runtime')
        end
        table.insert(args, target_path)

        local target_dir = vim.fn.fnamemodify(target_path, ':h')
        vim.notify("📦 Deploying Qt runtime via: " .. tostring(windeployqt), vim.log.levels.INFO)
        vim.notify("📦 Target: " .. vim.fn.fnamemodify(target_path, ':t'), vim.log.levels.INFO)
        local job_env = nil
        if #extra_paths > 0 then
            -- On Windows, some runtimes/tools rely on SYSTEMROOT/TEMP/etc.
            -- `environ()` gives us a full env snapshot; then we override PATH.
            job_env = vim.fn.environ()

            -- Windows env keys are case-insensitive, but Neovim's env table can
            -- preserve casing (commonly "Path"). Set both to be safe.
            local base_path = vim.env.PATH or vim.env.Path or job_env.PATH or job_env.Path or ''
            local new_path = prepend_path(base_path, extra_paths)
            job_env.PATH = new_path
            job_env.Path = new_path
            if deployment and deployment.vc then
                job_env.VCINSTALLDIR = deployment.vc
            end
        end

        local ok, job = pcall(vim.fn.jobstart, args, {
            cwd = target_dir,
            env = job_env,
            on_stdout = deployment and deployment.append or function(_, data)
                if data and #data > 0 then
                    for _, line in ipairs(data) do
                        if line and line ~= '' and not line:match('^%s*$') then
                            vim.schedule(function()
                                -- windeployqt reports most useful info on stdout
                                vim.notify("windeployqt: " .. line, vim.log.levels.INFO)
                            end)
                        end
                    end
                end
            end,
            on_stderr = deployment and deployment.append or function(_, data)
                if data and #data > 0 then
                    for _, line in ipairs(data) do
                        if line and line ~= '' and not line:match('^%s*$') then
                            vim.schedule(function()
                                vim.notify("windeployqt: " .. line, vim.log.levels.WARN)
                            end)
                        end
                    end
                end
            end,
            on_exit = function(_, code)
                vim.schedule(function()
                    if deployment and deployment.done then return deployment.done(code) end
                    if code == 0 then
                        vim.notify("✅ windeployqt completed", vim.log.levels.INFO)
                    else
                        vim.notify("❌ windeployqt failed (exit code: " .. tostring(code) .. ")", vim.log.levels.ERROR)
                        local ok_fallback, why = fallback_copy_adjacent_dlls(target_path, build_type or M._last_build_type)
                        if not ok_fallback and why and why ~= '' then
                            vim.notify('⚠️  Fallback DLL copy skipped: ' .. tostring(why), vim.log.levels.WARN)
                        end
                    end
                    if deployment then deployment.finished(code) end
                end)
            end,
        })
        if not ok or job <= 0 then
            vim.notify("Cannot start windeployqt: " .. tostring(job), vim.log.levels.ERROR)
            return false
        end
        return true
    end

    if os_type == 'macos' then
        local macdeployqt = system.find_qt_tool('macdeployqt')
        if not macdeployqt then
            vim.notify("⚠️  macdeployqt not found; skip macOS Qt deployment", vim.log.levels.WARN)
            return false
        end

        -- macdeployqt expects an .app bundle. If a plain executable is provided, warn and skip.
        if not tostring(target_path):match('%.app$') then
            vim.notify("⚠️  macdeployqt expects a .app bundle; skip: " .. vim.fn.fnamemodify(target_path, ':t'), vim.log.levels.WARN)
            return false
        end

        local args = { macdeployqt, target_path }
        vim.notify("📦 Deploying Qt runtime: " .. vim.fn.fnamemodify(target_path, ':t'), vim.log.levels.INFO)
        vim.fn.jobstart(args, {
            on_stderr = function(_, data)
                if data and #data > 0 then
                    for _, line in ipairs(data) do
                        if line and line ~= '' and not line:match('^%s*$') then
                            vim.schedule(function()
                                vim.notify("macdeployqt: " .. line, vim.log.levels.WARN)
                            end)
                        end
                    end
                end
            end,
        })
        return true
    end

    -- Linux: linuxdeployqt is not part of Qt; run it only if available.
    if os_type == 'linux' then
        local linuxdeployqt = system.find_executable('linuxdeployqt')
        if not linuxdeployqt then
            -- Best-effort: rely on system Qt runtime / package manager.
            return false
        end

        local args = { linuxdeployqt, target_path, '-no-translations' }
        vim.notify("📦 Deploying Qt runtime: " .. vim.fn.fnamemodify(target_path, ':t'), vim.log.levels.INFO)
        vim.fn.jobstart(args, {
            on_stderr = function(_, data)
                if data and #data > 0 then
                    for _, line in ipairs(data) do
                        if line and line ~= '' and not line:match('^%s*$') then
                            vim.schedule(function()
                                vim.notify("linuxdeployqt: " .. line, vim.log.levels.WARN)
                            end)
                        end
                    end
                end
            end,
        })
        return true
    end

    return false
end

local function start_logged_job(command, options, output)
    options.on_stdout = output.append
    options.on_stderr = output.append
    local ok, job = pcall(vim.fn.jobstart, command, options)
    if not ok or job <= 0 then
        output.append(nil, { ("无法启动 %s：%s"):format(command[1], job), "" })
        options.on_exit(nil, ok and job or -1)
    end
end

local function export_after_cmake_build(project_root, build_dir, build_type, output)
    local cfg = get_config()
    if not (cfg.export and cfg.export.enabled) then
        output.close()
        return
    end

    local system = require('qt-assistant.core.system')
    local cmake_path = system.find_executable('cmake')
    if not cmake_path then
        output.append(nil, { "CMake executable not found on PATH.", "" })
        output.fail("CMake 导出", -1)
        return
    end

    local export_root = get_export_root(project_root)
    local ok, err = ensure_dir(export_root)
    if not ok then
        output.append(nil, { "无法创建导出目录：" .. tostring(err), "" })
        output.fail("CMake 导出", -1)
        return
    end

    local cmd = { cmake_path, '--install', build_dir }
    table.insert(cmd, '--prefix')
    table.insert(cmd, export_root)
    table.insert(cmd, '--config')
    table.insert(cmd, build_type or 'Release')

    vim.notify('📤 Exporting to: ' .. export_root, vim.log.levels.INFO)
    start_logged_job(cmd, {
        cwd = project_root,
        on_exit = function(_, exit_code)
            vim.schedule(function()
                if exit_code ~= 0 then
                    output.fail("CMake 导出", exit_code)
                    return
                end

                local pending, failed = 0, false
                local function finish_export()
                    if pending == 0 and not failed then output.close() end
                end
                local function deploy(target)
                    local bin = cmake_qt_bin(build_dir)
                    if system.get_os() ~= "windows" or not cfg.export.deploy_qt then
                        return run_qt_deploy_if_available(target, build_type, nil, bin)
                    end
                    pending = pending + 1
                    local started = run_qt_deploy_if_available(target, build_type, {
                        append = output.append,
                        finished = function(code)
                            failed = failed or code ~= 0
                            pending = pending - 1
                            finish_export()
                        end,
                    }, bin)
                    if not started then pending, failed = pending - 1, true end
                end
                vim.notify('✅ Export completed', vim.log.levels.INFO)

                -- Deploy Qt DLLs on Windows
                local file_manager = require('qt-assistant.core.file_manager')
                local project_name = vim.fn.fnamemodify(project_root, ":t")
                local bin_dir = export_root .. '/bin'
                local exe_suffix = (system.get_os() == 'windows') and '.exe' or ''

                -- Many templates set DEBUG_POSTFIX to "d". When building Debug with multi-config
                -- generators, the exported binaries are typically <name>d.exe. Best-effort: probe
                -- both without/with the postfix.
                local function resolve_executable(base_name)
                    local candidates = {
                        bin_dir .. '/' .. base_name .. exe_suffix,
                        bin_dir .. '/' .. base_name .. 'd' .. exe_suffix,
                    }
                    if M.xmake_mode(build_type) == "debug" then
                        candidates[1], candidates[2] = candidates[2], candidates[1]
                    end
                    for _, p in ipairs(candidates) do
                        if file_manager.file_exists(p) then
                            return p
                        end
                    end
                    return nil
                end

                -- Prefer deploying bundles on macOS when they exist.
                local main_target = resolve_executable(project_name)
                if system.get_os() == 'macos' then
                    local main_app = bin_dir .. '/' .. project_name .. '.app'
                    if vim.fn.isdirectory(main_app) == 1 then
                        main_target = main_app
                    end
                end
                if main_target and (file_manager.file_exists(main_target) or vim.fn.isdirectory(main_target) == 1) then
                    deploy(main_target)
                end

                if cfg.export.include_tests then
                    local tests_target = resolve_executable(project_name .. '_tests')
                    if tests_target then
                        deploy(tests_target)
                    end
                end

                if cfg.export.include_demo then
                    local demo_target = resolve_executable(project_name .. '_demo')
                    if demo_target then
                        deploy(demo_target)
                    end
                end
                finish_export()
            end)
        end
    }, output)
end

-- Install project (CMake and xmake)
function M.install_project(prefix)
    vim.schedule(function()
        local build_system = M.detect_build_system()
        local project_root = get_config().project_root
        local system = require('qt-assistant.core.system')

        if build_system == "xmake" then
            local xmake_path = system.find_executable("xmake")
            if not xmake_path then
                vim.notify("❌ xmake not found. Install it from https://xmake.io", vim.log.levels.ERROR)
                return
            end
            local cmd = M.xmake_install_argv(xmake_path, project_root, prefix)
            vim.notify("📦 Installing project with xmake...", vim.log.levels.INFO)
            vim.fn.jobstart(cmd, {
                cwd = project_root,
                on_exit = function(_, exit_code)
                    vim.schedule(function()
                        if exit_code == 0 then
                            vim.notify("✅ Install completed", vim.log.levels.INFO)
                        else
                            vim.notify("❌ Install failed (exit code: " .. exit_code .. ")", vim.log.levels.ERROR)
                        end
                    end)
                end
            })
            return
        end

        if build_system ~= "cmake" then
            vim.notify("❌ Install is supported for CMake and xmake projects", vim.log.levels.ERROR)
            return
        end

        local build_dir = require("qt-assistant.core.project_layout").build_dir(project_root, build_system)
        if vim.fn.isdirectory(build_dir) ~= 1 then
            vim.notify("❌ Build directory not found. Please run :QtBuild first.", vim.log.levels.ERROR)
            return
        end

        local cmake_path = system.find_executable("cmake")
        if not cmake_path then
            vim.notify("❌ CMake not found. Please install CMake.", vim.log.levels.ERROR)
            return
        end

        local cmd = { cmake_path, "--install", build_dir }
        local build_type = build_mode.get(project_root)
        table.insert(cmd, "--config")
        table.insert(cmd, build_type)

        if prefix and prefix ~= "" then
            table.insert(cmd, "--prefix")
            table.insert(cmd, prefix)
        end

        vim.notify("📦 Installing project...", vim.log.levels.INFO)

        vim.fn.jobstart(cmd, {
            cwd = project_root,
            on_stderr = function(_, data)
                if data and #data > 0 then
                    for _, line in ipairs(data) do
                        if line and line ~= "" and not line:match("^%s*$") then
                            vim.schedule(function()
                                vim.notify("Install: " .. line, vim.log.levels.WARN)
                            end)
                        end
                    end
                end
            end,
            on_exit = function(_, exit_code)
                vim.schedule(function()
                    if exit_code == 0 then
                        vim.notify("✅ Install completed", vim.log.levels.INFO)
                    else
                        vim.notify("❌ Install failed (exit code: " .. exit_code .. ")", vim.log.levels.ERROR)
                    end
                end)
            end
        })
    end)
end

-- Package project (CMake + CPack only)
function M.package_project()
    vim.schedule(function()
        local build_system = M.detect_build_system()
        local project_root = get_config().project_root
        local build_dir = require("qt-assistant.core.project_layout").build_dir(project_root, build_system)
        if vim.fn.isdirectory(build_dir) ~= 1 then
            vim.notify("❌ Build directory not found. Please run :QtBuild first.", vim.log.levels.ERROR)
            return
        end

        if build_system == "cmake" then
            local system = require('qt-assistant.core.system')
            local cmake_path = system.find_executable("cmake")
            if not cmake_path then
                vim.notify("❌ CMake not found. Please install CMake.", vim.log.levels.ERROR)
                return
            end

            local build_type = build_mode.get(project_root)
            local cmd = { cmake_path, "--build", build_dir, "--target", "package" }
            table.insert(cmd, "--config")
            table.insert(cmd, build_type)

            vim.notify("📦 Packaging project (CPack)...", vim.log.levels.INFO)

            vim.fn.jobstart(cmd, {
                cwd = project_root,
                on_stderr = function(_, data)
                    if data and #data > 0 then
                        for _, line in ipairs(data) do
                            if line and line ~= "" and not line:match("^%s*$") then
                                vim.schedule(function()
                                    vim.notify("Package: " .. line, vim.log.levels.WARN)
                                end)
                            end
                        end
                    end
                end,
                on_exit = function(_, exit_code)
                    vim.schedule(function()
                        if exit_code == 0 then
                            vim.notify("✅ Package completed", vim.log.levels.INFO)
                        else
                            vim.notify("❌ Package failed (exit code: " .. exit_code .. ")", vim.log.levels.ERROR)
                        end
                    end)
                end
            })

            return
        end

        if build_system == "qmake" then
            local system = require('qt-assistant.core.system')
            local project_name = vim.fn.fnamemodify(project_root, ":t")
            local zip_path = build_dir .. "/" .. project_name .. ".zip"

            local function escape_ps_single_quotes(s)
                return tostring(s):gsub("'", "''")
            end

            if system.get_os() == 'windows' then
                local pwsh = system.find_executable('pwsh') or system.find_executable('powershell')
                if not pwsh then
                    vim.notify("❌ PowerShell not found (pwsh/powershell). Cannot create ZIP.", vim.log.levels.ERROR)
                    return
                end

                local build_dir_escaped = escape_ps_single_quotes(build_dir)
                local zip_path_escaped = escape_ps_single_quotes(zip_path)
                local ps_cmd = "Compress-Archive -Path (Join-Path '" .. build_dir_escaped .. "' '*') -DestinationPath '" .. zip_path_escaped .. "' -Force"
                local cmd = { pwsh, "-NoProfile", "-NonInteractive", "-Command", ps_cmd }

                vim.notify("📦 Packaging project (ZIP)...", vim.log.levels.INFO)
                vim.fn.jobstart(cmd, {
                    cwd = project_root,
                    on_stderr = function(_, data)
                        if data and #data > 0 then
                            for _, line in ipairs(data) do
                                if line and line ~= "" and not line:match("^%s*$") then
                                    vim.schedule(function()
                                        vim.notify("Package: " .. line, vim.log.levels.WARN)
                                    end)
                                end
                            end
                        end
                    end,
                    on_exit = function(_, exit_code)
                        vim.schedule(function()
                            if exit_code == 0 then
                                vim.notify("✅ ZIP created: " .. zip_path, vim.log.levels.INFO)
                            else
                                vim.notify("❌ ZIP failed (exit code: " .. exit_code .. ")", vim.log.levels.ERROR)
                            end
                        end)
                    end
                })

                return
            end

            local zip_exe = system.find_executable('zip')
            if not zip_exe then
                vim.notify("❌ 'zip' not found. Please install zip to package qmake builds.", vim.log.levels.ERROR)
                return
            end

            local cmd = { zip_exe, "-r", zip_path, "." }
            vim.notify("📦 Packaging project (ZIP)...", vim.log.levels.INFO)
            vim.fn.jobstart(cmd, {
                cwd = build_dir,
                on_stderr = function(_, data)
                    if data and #data > 0 then
                        for _, line in ipairs(data) do
                            if line and line ~= "" and not line:match("^%s*$") then
                                vim.schedule(function()
                                    vim.notify("Package: " .. line, vim.log.levels.WARN)
                                end)
                            end
                        end
                    end
                end,
                on_exit = function(_, exit_code)
                    vim.schedule(function()
                        if exit_code == 0 then
                            vim.notify("✅ ZIP created: " .. zip_path, vim.log.levels.INFO)
                        else
                            vim.notify("❌ ZIP failed (exit code: " .. exit_code .. ")", vim.log.levels.ERROR)
                        end
                    end)
                end
            })

            return
        end

        if build_system == "xmake" then
            vim.notify("QtPackage does not invent an xmake pack spec. Add pack rules to xmake.lua, or package CMake projects with CPack.", vim.log.levels.WARN)
            return
        end

        vim.notify("❌ No build system detected (CMakeLists.txt, *.pro, or xmake.lua)", vim.log.levels.ERROR)
    end)
end

local function cmake_advice(log)
    local lower = log:lower()
    if log:find("STL1000", 1, true) then
        local minimum = log:match("expected Clang ([%d.]+)")
        return "Clang 与当前 MSVC 标准库不兼容"
            .. (minimum and ("，需要 Clang " .. minimum .. " 或更新版本。") or "。")
            .. "可用已安装的 Visual Studio C++ 工具链配置新的构建目录，或更新 LLVM 后重新配置。",
            "https://releases.llvm.org/"
    elseif lower:find("qt[56]config%.cmake") or log:find("未找到Qt5或Qt6", 1, true) then
        return "CMake 未找到项目需要的 Qt。运行 :QtSelectKit（如可用），或将已安装 kit 的路径加入 CMAKE_PREFIX_PATH。核对 Qt 版本、架构和编译器。",
            "https://doc.qt.io/qt-6/cmake-making-qt-available.html"
    elseif lower:find("cmake executable not found", 1, true) then
        return "找不到 CMake。检查安装路径是否在 PATH 中，或打开官方页面查看安装方式。",
            "https://cmake.org/download/"
    elseif lower:find("cmake_make_program", 1, true) then
        return "CMake 找不到生成器对应的构建程序。核对 Ninja、Make 或 MSBuild 是否已安装并可用。",
            "https://cmake.org/cmake/help/latest/variable/CMAKE_MAKE_PROGRAM.html"
    elseif lower:find("cmake_cxx_compiler", 1, true) or lower:find("cmake_c_compiler", 1, true) then
        return "CMake 无法使用当前编译器。检查工具链是否已安装，以及终端能否找到编译器。切换编译器时使用新的构建目录。",
            "https://cmake.org/cmake/help/latest/manual/cmake.1.html"
    elseif lower:find("does not match the generator", 1, true)
        or lower:find("does not match the source", 1, true) then
        return "已有 CMake 缓存对应其他生成器或源码目录。选择新的构建目录后重新配置。",
            "https://cmake.org/cmake/help/latest/manual/cmake.1.html"
    elseif lower:find("unresolved external symbol", 1, true) or lower:find("undefined reference", 1, true) then
        return "链接失败。检查报错符号所属的库是否链接，以及库与当前构建的架构和配置是否一致。"
    elseif lower:find("file install cannot find", 1, true) or lower:find("cmake_install.cmake", 1, true) then
        return "检查 CMake 安装规则指向的文件是否已生成，并确认构建和导出使用相同的配置。",
            "https://cmake.org/cmake/help/latest/manual/cmake.1.html#install-a-project"
    elseif lower:find("lnk1104", 1, true) or lower:find("cannot open output file", 1, true) then
        return "无法打开链接文件。核对报错路径；如果是输出的可执行文件，请关闭正在运行的实例再重试。"
    elseif lower:find("permission denied", 1, true) or lower:find("access is denied", 1, true) then
        return "构建进程无法访问文件。检查输出路径的权限，以及目标程序是否仍在运行并占用文件。"
    end
    return "请先查看输出窗口中最早出现的错误，或复制日志继续排查。"
end

local function install_build_tool(package)
    local winget = vim.fn.exepath("winget")
    if winget == "" then
        vim.notify("找不到 WinGet。请检查 Windows 应用安装程序。", vim.log.levels.ERROR)
        return
    end
    vim.cmd("botright new")
    vim.bo.bufhidden = "wipe"
    local job = vim.fn.jobstart({ winget, "install", "--id", package, "--exact", "--source", "winget" }, {
        term = true,
        on_exit = function(_, code)
            vim.schedule(function()
                if code == 0 then
                    vim.notify("安装完成。请重开 Neovim 以加载新的 PATH，再运行 :QtBuild。")
                else
                    vim.notify("WinGet 安装未完成，请查看终端输出。退出码 " .. code, vim.log.levels.WARN)
                end
            end)
        end,
    })
    if job <= 0 then
        vim.notify("无法启动 WinGet。", vim.log.levels.ERROR)
    else
        vim.cmd.startinsert()
    end
end

local build_with_cmake_async

local function retry_with_vs2022(context)
    local build_dir = vim.fs.normalize(context.build_dir)
    local backup = build_dir .. ".clang-backup-" .. os.date("%Y%m%d-%H%M%S")
    if vim.uv.fs_lstat(backup) then
        vim.notify("备份路径已存在，已取消重配。", vim.log.levels.ERROR)
        return
    end
    local ok, err = vim.uv.fs_rename(build_dir, backup)
    if not ok then
        vim.notify("无法备份旧构建目录：" .. tostring(err), vim.log.levels.ERROR)
        return
    end
    vim.notify("旧构建目录已备份到 " .. backup)
    build_with_cmake_async(context.project_root, build_dir, context.build_type, context.opts, {
        "-G", "Visual Studio 17 2022", "-A", "x64",
        "-D" .. context.qt_package .. "_DIR=" .. context.qt_dir,
    })
end

local function vs_recovery(log, context)
    if not context or not log:find("STL1000", 1, true) then
        return false
    end
    local expected = vim.fs.normalize(require("qt-assistant.core.project_layout").build_dir(context.project_root, "cmake"))
    if vim.fs.normalize(context.build_dir) ~= expected then
        return false
    end
    local stat = vim.uv.fs_lstat(expected)
    local cache = vim.fs.joinpath(expected, "CMakeCache.txt")
    if not stat or stat.type ~= "directory" or vim.fn.filereadable(cache) ~= 1 then
        return false
    end
    for _, line in ipairs(vim.fn.readfile(cache)) do
        if line:match("^CMAKE_TOOLCHAIN_FILE:[^=]+=[^%s]") then return false end
        local package, dir = line:match("^(Qt[56])_DIR:[^=]+=(.+)$")
        if dir and vim.fs.normalize(dir):lower():find("/msvc%d+_64/") and vim.fn.isdirectory(dir) == 1 then
            context.qt_package, context.qt_dir = package, dir
        end
    end
    return context.qt_dir ~= nil
end

local function open_build_output(context)
    local buffer = vim.api.nvim_create_buf(false, true)
    vim.bo[buffer].bufhidden = "wipe"
    local window = vim.api.nvim_open_win(buffer, false, {
        split = "below",
        win = -1,
        height = math.max(1, math.min(14, math.floor(vim.o.lines / 3))),
        style = "minimal",
    })
    local channel = vim.api.nvim_open_term(buffer, {})
    vim.bo[buffer].scrollback = 10000
    vim.keymap.set({ "n", "t" }, "<Esc>", function()
        if vim.api.nvim_win_is_valid(window) and vim.api.nvim_win_get_buf(window) == buffer then
            pcall(vim.api.nvim_win_close, window, true)
        end
    end, { buffer = buffer })

    local chunks = {}
    local function append(_, data)
        if data then
            chunks[#chunks + 1] = table.concat(data, "\n")
            if vim.api.nvim_buf_is_valid(buffer) then
                pcall(vim.api.nvim_chan_send, channel, table.concat(data, "\r\n"))
            end
        end
    end

    local function close()
        if vim.api.nvim_win_is_valid(window) and vim.api.nvim_win_get_buf(window) == buffer then
            pcall(vim.api.nvim_win_close, window, true)
        end
    end

    local function fail(stage, code)
        local log = table.concat(chunks)
        local advice, url = cmake_advice(log)
        local summary = ("%s失败（退出码 %s）"):format(stage, code)
        local first_error
        for _, line in ipairs(vim.split(log, "\n", { plain = true, trimempty = true })) do
            local lower = line:lower()
            if lower:find("error", 1, true) or lower:find("错误", 1, true) then
                first_error = line
                break
            end
        end
        if first_error then summary = summary .. "\n" .. first_error end
        append(nil, { "", summary, advice, "" })
        vim.notify(summary .. "\n" .. advice, vim.log.levels.ERROR)
        if #vim.api.nvim_list_uis() == 0 then return end
        local choices = { "保留输出窗口", "复制日志到寄存器" }
        if url then choices[#choices + 1] = "打开官方说明" end
        local install_choice, package
        local retry_choice = "备份旧 build，用 VS 2022 x64 重新配置并构建"
        if vim.fn.has("win32") == 1 then
            local lower = log:lower()
            if lower:find("cmake executable not found", 1, true) then
                package = "Kitware.CMake"
            elseif lower:find("cmake_make_program", 1, true) and lower:find("ninja", 1, true) then
                package = "Ninja-build.Ninja"
            end
            if package and vim.fn.exepath("winget") ~= "" then
                install_choice = "通过 WinGet 安装 " .. package
                choices[#choices + 1] = install_choice
            end
            if vs_recovery(log, context) then choices[#choices + 1] = retry_choice end
        end
        vim.ui.select(choices, { prompt = "构建失败后的操作" }, function(choice)
            if choice == "复制日志到寄存器" then
                vim.fn.setreg('"', log)
                vim.notify("构建日志已复制到默认寄存器")
            elseif choice == "打开官方说明" then
                vim.ui.open(url)
            elseif choice == retry_choice then
                retry_with_vs2022(context)
            elseif choice and choice == install_choice then
                install_build_tool(package)
            end
        end)
    end

    return { append = append, close = close, fail = fail }
end

-- Build with CMake (async)
build_with_cmake_async = function(project_root, build_dir, build_type, opts, configure_args)
    local system = require('qt-assistant.core.system')
    local cmake_path = system.find_executable("cmake")
    
    if not cmake_path then
        local output = open_build_output()
        output.append(nil, { "CMake executable not found on PATH.", "" })
        output.fail("CMake 启动", -1)
        if opts and opts.on_failure then
            opts.on_failure(-1)
        end
        return
    end
    
    local database = require("qt-assistant.core.cmake_database")
    local prepared, query_err = pcall(database.prepare, build_dir)
    if not prepared then vim.notify(tostring(query_err), vim.log.levels.WARN) end

    -- Configure step
    local configure_cmd = {
        cmake_path, 
        "-B", build_dir, 
        "-S", project_root,
        "-DCMAKE_BUILD_TYPE=" .. build_type,
        "-DCMAKE_EXPORT_COMPILE_COMMANDS=ON"
    }
    vim.list_extend(configure_cmd, configure_args or {})
    
    -- Add vcpkg toolchain file if enabled
    local config = get_config()
    if config.vcpkg and config.vcpkg.enabled then
        local vcpkg_toolchain = require('qt-assistant.core.config').get_vcpkg_toolchain_file()
        if vcpkg_toolchain then
            table.insert(configure_cmd, "-DCMAKE_TOOLCHAIN_FILE=" .. vcpkg_toolchain)
            vim.notify("🔧 Using vcpkg toolchain: " .. vcpkg_toolchain, vim.log.levels.INFO)
        else
            vim.notify("⚠️  vcpkg enabled but toolchain file not found", vim.log.levels.WARN)
        end
    end
    
    vim.notify("⚙️  Configuring with CMake...", vim.log.levels.INFO)
    local output = open_build_output({
        project_root = project_root, build_dir = build_dir, build_type = build_type, opts = opts,
    })
    
    start_logged_job(configure_cmd, {
        cwd = project_root,
        on_exit = function(_, exit_code)
            vim.schedule(function()
                if exit_code == 0 then
                    vim.notify("✅ CMake configure completed", vim.log.levels.INFO)
                    local ok, err = pcall(database.publish, project_root, build_dir, build_type)
                    if not ok then
                        vim.notify("CMake 未能更新 compile_commands.json：" .. tostring(err), vim.log.levels.WARN)
                    end
                    M.start_cmake_build(cmake_path, project_root, build_dir, build_type, opts, output)
                else
                    output.fail("CMake 配置", exit_code)
                    if opts and opts.on_failure then
                        opts.on_failure(exit_code)
                    end
                end
            end)
        end
    }, output)
end
M.build_with_cmake_async = build_with_cmake_async

-- Start CMake build step
function M.start_cmake_build(cmake_path, project_root, build_dir, build_type, opts, output)
    local build_cmd = { cmake_path, "--build", build_dir }

    -- For multi-config generators (Visual Studio, Xcode, Ninja Multi-Config), passing --config is required.
    -- It's harmless/ignored for most single-config generators.
    if build_type and tostring(build_type) ~= "" then
        table.insert(build_cmd, "--config")
        table.insert(build_cmd, build_type)
    end

    table.insert(build_cmd, "--parallel")
    
    vim.notify("🔨 Building project...", vim.log.levels.INFO)
    output = output or open_build_output({
        project_root = project_root, build_dir = build_dir, build_type = build_type, opts = opts,
    })
    
    start_logged_job(build_cmd, {
        cwd = project_root,
        on_exit = function(_, exit_code)
            vim.schedule(function()
                if exit_code == 0 then
                    vim.notify("🎉 Build completed successfully!", vim.log.levels.INFO)
                    export_after_cmake_build(project_root, build_dir, build_type, output)
                    if opts and opts.on_success then
                        opts.on_success()
                    end
                else
                    output.fail("CMake 构建", exit_code)
                    if opts and opts.on_failure then
                        opts.on_failure(exit_code)
                    end
                end
            end)
        end
    }, output)
end

local function qmake_target_name(root)
    local pro = vim.fn.glob(root .. "/*.pro", false, true)[1]
    if not pro then return nil end
    local declared
    for _, line in ipairs(vim.fn.readfile(pro)) do
        local value = line:match("^%s*TARGET%s*=%s*(.-)%s*$")
        if value then
            value = vim.trim(value:gsub("#.*$", "")):gsub('^"(.*)"$', "%1"):gsub("^'(.*)'$", "%1")
            if value:match("^[%w_.%-][%w_. %-]*$") then declared = value end
        end
    end
    return declared or vim.fn.fnamemodify(pro, ":t:r")
end

-- Build with qmake (async)
function M.build_with_qmake_async(project_root, build_dir, opts)
    local system = require('qt-assistant.core.system')
    local qmake_path = system.find_qt_tool("qmake")
    
    if not qmake_path then
        vim.notify("❌ qmake not found. Please install Qt development tools.", vim.log.levels.ERROR)
        if opts and opts.on_failure then
            opts.on_failure(-1)
        end
        return
    end
    
    -- Find .pro file
    local pro_files = vim.fn.glob(project_root .. "/*.pro", false, true)
    if #pro_files == 0 then
        vim.notify("❌ No .pro file found", vim.log.levels.ERROR)
        if opts and opts.on_failure then
            opts.on_failure(-1)
        end
        return
    end
    
    local pro_file = pro_files[1]
    
    vim.notify("⚙️  Configuring with qmake...", vim.log.levels.INFO)
    
    -- Generate Makefile
    local qmake_cmd = {qmake_path, pro_file, "-o", build_dir .. "/Makefile"}
    
    local output = open_build_output()
    start_logged_job(qmake_cmd, {
        cwd = build_dir,
        on_exit = function(_, exit_code)
            vim.schedule(function()
                if exit_code == 0 then
                    vim.notify("✅ qmake completed", vim.log.levels.INFO)
                    M.start_make_build(project_root, build_dir, opts, output)
                else
                    output.fail("qmake 配置", exit_code)
                    if opts and opts.on_failure then
                        opts.on_failure(exit_code)
                    end
                end
            end)
        end
    }, output)
end

-- Start make build
function M.start_make_build(project_root, build_dir, opts, output)
    local system = require('qt-assistant.core.system')
    local make_tool = system.find_executable('mingw32-make')
        or system.find_executable('nmake')
        or system.find_executable('make')

    output = output or open_build_output()
    if not make_tool then
        output.append(nil, { "未找到 mingw32-make、nmake 或 make。请启动与 Qt kit 匹配的工具链环境。", "" })
        output.fail("Make 启动", -1)
        if opts and opts.on_failure then
            opts.on_failure(-1)
        end
        return
    end

    local make_cmd
    if make_tool:lower():find('nmake') then
        -- nmake does not support -j, keep invocation simple
        make_cmd = {make_tool}
    else
        make_cmd = {make_tool, "-j4"}
    end

    vim.notify("🔨 Building with " .. vim.fn.fnamemodify(make_tool, ':t') .. "...", vim.log.levels.INFO)
    
    start_logged_job(make_cmd, {
        cwd = build_dir,
        on_exit = function(_, exit_code)
            vim.schedule(function()
                if exit_code == 0 then
                    output.close()
                    vim.notify("🎉 Build completed successfully!", vim.log.levels.INFO)

                    -- Best-effort export for qmake builds: copy main exe to export/bin and deploy Qt runtime on Windows.
                    local cfg = get_config()
                    if cfg.export and cfg.export.enabled then
                        local export_root = get_export_root(project_root)
                        ensure_dir(export_root .. '/bin')
                        local src_exe = M.find_project_executable(M._last_build_type, project_root, "qmake")
                        local dst_exe = src_exe and (export_root .. '/bin/' .. vim.fs.basename(src_exe))

                        local file_manager = require('qt-assistant.core.file_manager')
                        if src_exe and file_manager.file_exists(src_exe) then
                            local ok, err = file_manager.copy_file(src_exe, dst_exe)
                            if ok then
                                vim.notify('📤 Exported executable to: ' .. dst_exe, vim.log.levels.INFO)
                                run_qt_deploy_if_available(dst_exe)
                            else
                                vim.notify('qmake executable export failed: ' .. tostring(err), vim.log.levels.WARN)
                            end
                        else
                            vim.notify('⚠️  qmake build succeeded but executable not found for export: ' .. build_dir, vim.log.levels.WARN)
                        end
                    end
                    if opts and opts.on_success then
                        opts.on_success()
                    end
                else
                    output.fail("Make 构建", exit_code)
                    if opts and opts.on_failure then
                        opts.on_failure(exit_code)
                    end
                end
            end)
        end
    }, output)
end

-- Run project (async)
function M.run_project(opts)
    opts = opts or {}
    local project_root = opts.project_root or get_config().project_root
    local build_type = opts.build_type or build_mode.get(project_root)
    vim.schedule(function()
        if opts.can_start and not opts.can_start() then return end
        local system = require("qt-assistant.core.system")
        local build_system = opts.build_system or M.detect_build_system(project_root)
        local output = require("qt-assistant.core.run_output")
        local request = {
            kind = "project", owner = opts.owner, match = opts.match, can_start = opts.can_start,
        }
        local run = opts.replace and output.replace or output.start
        local exe = M.find_project_executable(build_type, project_root, build_system)
        if exe and not M.artifact_matches_mode(exe, build_type, project_root, build_system) then
            vim.notify("检测到 " .. exe .. " 并非 " .. build_type .. " 模式的产物", vim.log.levels.WARN)
            exe = nil
        end
        if not exe and build_system and build_system ~= "qmake" then
            -- 避免运行到其它构建模式的产物：先按当前模式构建，再重新运行。
            local choice = vim.fn.confirm(
                "构建模式 " .. build_type .. " 尚未构建，是否立即构建？",
                "&立即构建\n&取消", 2)
            if choice == 1 then
                M.build_project(build_type, {
                    project_root = project_root,
                    build_system = build_system,
                    on_success = function()
                        M.run_project(vim.tbl_extend("force", opts, { build_type = build_type, project_root = project_root }))
                    end,
                })
            end
            return
        end
        if output.is_gui(exe) then
            local last = M._last_xmake
            local paths = build_system == "xmake" and last and last.root == project_root and last.exe == exe and last.dirs
            if build_system == "cmake" then
                paths = cmake_qt_bin(require("qt-assistant.core.project_layout").build_dir(project_root, build_system))
            end
            return run({ exe }, project_root, true, paths, request)
        end
        if build_system == "xmake" then
            local xmake = system.find_executable("xmake")
            if not xmake then return vim.notify("xmake not found", vim.log.levels.ERROR) end
            return run(M.xmake_run_argv(xmake, project_root), project_root, false, nil, request)
        end
        if exe then return run({ exe }, project_root, false, nil, request) end
        vim.notify("❌ Executable not found. Please build the project first.", vim.log.levels.ERROR)
    end)
end

function M.xmake_target_names(project_root)
    project_root = project_root or get_config().project_root
    local path = project_root .. "/xmake.lua"
    if vim.fn.filereadable(path) ~= 1 then
        return {}
    end
    local content = table.concat(vim.fn.readfile(path), "\n")
    local names = {}
    local seen = {}
    local function add(name)
        if name and name ~= "" and not seen[name] then
            seen[name] = true
            table.insert(names, name)
        end
    end
    for name in content:gmatch('target%s*%(%s*"([^"]+)"') do
        add(name)
    end
    for name in content:gmatch("target%s*%(%s*'([^']+)'") do
        add(name)
    end
    return names
end

function M.find_project_executable(build_type, project_root, build_system, opts)
    local root = project_root or get_config().project_root
    local system = require('qt-assistant.core.system')
    local names = { vim.fn.fnamemodify(root, ":t") }
    local dual = project_has_build_file(root, 'cmake') and project_has_build_file(root, 'xmake')
    build_system = build_system or M.detect_build_system(root)
    if build_system == "qmake" then
        local target = qmake_target_name(root)
        if target then names = { target } end
    end
    local use_xmake = build_system == 'xmake'
    local xmake_debug_only = use_xmake and opts and opts.xmake_debug_only
    local xmake_layout_only = use_xmake and (dual or xmake_debug_only)
    if use_xmake then
        vim.list_extend(names, M.xmake_target_names(root))
    end

    local exe_suffix = system.get_os() == "windows" and ".exe" or ""
    local backend = build_system
    local build_dir = require("qt-assistant.core.project_layout").build_dir(root, backend)
    -- Older dual projects placed CMakeCache.txt in build/ before the split.
    if backend == "cmake" and dual and vim.fn.filereadable(build_dir .. "/CMakeCache.txt") == 0
        and vim.fn.isdirectory(build_dir .. "/bin") == 0
        and vim.fn.filereadable(root .. "/build/CMakeCache.txt") == 1 then
        build_dir = root .. "/build"
    end
    local cmake_cache = build_dir .. "/CMakeCache.txt"
    if build_system == 'cmake' and vim.fn.filereadable(cmake_cache) == 1 then
        for _, line in ipairs(vim.fn.readfile(cmake_cache)) do
            local name = line:match('^CMAKE_PROJECT_NAME:[^=]+=([^/\\]+)$')
            if name then
                table.insert(names, name)
                break
            end
        end
    end
    local mode = M.xmake_mode(build_type or M._last_build_type)
    local last = M._last_xmake
    if backend == "xmake" and last and last.root == root and last.mode == mode and vim.fn.filereadable(last.exe) == 1 then
        return last.exe
    end
    local os_dir = ({ windows = "windows", macos = "macosx", linux = "linux" })[system.get_os()] or "linux"
    local xmake_dir = build_dir .. '/' .. os_dir
    local xmake_prefix = vim.fs.normalize(xmake_dir) .. '/'
    local archs = { "x86_64", "arm64", "i386", "aarch64", "x64", "x86" }
    local modes = xmake_debug_only and { mode } or { mode, "debug", "release", "releasedbg" }

    local function exists(path)
        return vim.fn.filereadable(path) == 1 or vim.fn.executable(path) == 1
    end

    if backend == "cmake" then
        local config = ({ debug = "Debug", release = "Release", releasedbg = "RelWithDebInfo",
            minsizerel = "MinSizeRel" })[mode]
        -- Prefer the selected configuration before probing other build directories.
        for _, dir in ipairs({ "/bin/" .. config, "/" .. config, "/bin", "" }) do
            for _, name in ipairs(names) do
                for _, suffix in ipairs(mode == "debug" and { "d", "" } or { "" }) do
                    local path = build_dir .. dir .. "/" .. name .. suffix .. exe_suffix
                    if exists(path) then return path end
                end
            end
        end
        -- A fresh session may only have a Debug build available.
        for _, name in ipairs(vim.deepcopy(names)) do
            table.insert(names, name .. "d")
        end
    end

    local seen = {}
    for _, name in ipairs(names) do
        if not seen[name] then
            seen[name] = true
            local exe = name .. exe_suffix
            local candidates = not xmake_layout_only and {
                build_dir .. "/" .. exe,
                build_dir .. "/" .. (mode == "debug" and "Debug" or "Release") .. "/" .. exe,
                build_dir .. "/Debug/" .. exe,
                build_dir .. "/Release/" .. exe,
                build_dir .. "/RelWithDebInfo/" .. exe,
                build_dir .. "/bin/" .. exe,
                build_dir .. "/bin/" .. (mode == "debug" and "Debug" or "Release") .. "/" .. exe,
                build_dir .. "/bin/Debug/" .. exe,
                build_dir .. "/bin/Release/" .. exe,
            } or {}
            if not dual or use_xmake then
                for _, m in ipairs(modes) do
                    for _, arch in ipairs(archs) do
                        table.insert(candidates, string.format("%s/%s/%s/%s", xmake_dir, arch, m, exe))
                    end
                end
            end
            for _, path in ipairs(candidates) do
                if exists(path) then
                    return path
                end
            end
            local search_dir = xmake_layout_only and xmake_dir or build_dir
            local matches = vim.fn.glob(search_dir .. "/**/" .. exe, false, true)
            if type(matches) == "table" then
                for _, path in ipairs(matches) do
                    local normalized = vim.fs.normalize(path)
                    local is_xmake_output = vim.startswith(normalized, xmake_prefix)
                    local is_debug_output = not xmake_debug_only
                        or normalized:sub(#xmake_prefix + 1):find('/' .. mode .. '/', 1, true)
                    if is_debug_output and (not dual or use_xmake or not is_xmake_output) and exists(path) then
                        return path
                    end
                end
            end
        end
    end
    return nil
end

-- Case-insensitive scan of path segments for a known build-config folder name.
-- Returns the matched segment (original case), or nil when none matches. The
-- segment closest to the executable wins, so a source directory that happens to
-- be named "Release" does not shadow the real per-config output directory.
local function config_segment(path, names)
    local matched
    for _, part in ipairs(vim.split(path, "[/\\]", { trimempty = true })) do
        for name in pairs(names) do
            if part:lower() == name:lower() then matched = name end
        end
    end
    return matched
end

-- Verify a located executable really belongs to the selected build mode.
-- Layouts that cannot be verified (qmake, custom output paths) are allowed through.
function M.artifact_matches_mode(exe, build_type, project_root, build_system)
    build_system = build_system or M.detect_build_system(project_root)
    if not exe or build_system == "qmake" then return true end
    local mode = M.xmake_mode(build_type)
    if build_system == "xmake" then
        local last = M._last_xmake
        if last and last.root == project_root and last.exe == exe then
            return last.mode == mode
        end
        local segment = config_segment(exe, { debug = true, release = true, releasedbg = true, minsizerel = true })
        return segment == nil or segment:lower() == mode
    end
    local configs = { debug = "Debug", release = "Release", releasedbg = "RelWithDebInfo",
        minsizerel = "MinSizeRel" }
    local selected = configs[mode]
    local segment = config_segment(exe, { Debug = true, Release = true, RelWithDebInfo = true, MinSizeRel = true })
    if segment then return segment == selected end
    -- Single-config generators keep one build directory: trust CMAKE_BUILD_TYPE.
    local build_dir = require("qt-assistant.core.project_layout").build_dir(project_root, build_system)
    local cache = vim.fs.joinpath(build_dir, "CMakeCache.txt")
    if vim.fn.filereadable(cache) == 1 then
        for _, line in ipairs(vim.fn.readfile(cache)) do
            local value = configs[vim.trim(line:match("^CMAKE_BUILD_TYPE:[^=]+=(.*)$") or ""):lower()]
            if value then return value == selected end
        end
    end
    return true
end

-- Ask XMake for the configured targets, including modules and custom output paths.
local function deploy_xmake_outputs(xmake, root, output, finish)
    local cfg = get_config().export
    if require("qt-assistant.core.system").get_os() ~= "windows" or not (cfg and cfg.deploy_qt) then
        return finish(0)
    end
    local query = [[
        import("core.project.config")
        config.load()
        import("core.project.project")
        import("private.action.run.runenvs")
        local vc = ""
        if config.get("vs") then
            import("detect.sdks.find_vstudio")
            local vs = find_vstudio()[config.get("vs")]
            local vars = vs and vs.vcvarsall[config.arch()]
            vc = vars and vars.VCInstallDir or ""
        end
        for _, t in pairs(project.targets()) do
            if t:is_default() and t:kind() == "binary" then
                local add, set = runenvs.make(t)
                print("QTEXE|" .. path.absolute(t:targetfile()) .. "|" .. (config.mode() or "") .. "|" .. (config.get("qt") or "") .. "|" .. vc .. "|" .. t:name() .. "|" .. path.joinenv(set.PATH or add.PATH or {}))
            end
        end
    ]]
    local targets = {}
    local function deploy(index)
        local target = targets[index]
        if not target then
            local primary = targets[1]
            if primary then
                local modes = { debug = "Debug", release = "Release", releasedbg = "RelWithDebInfo", minsizerel = "MinSizeRel" }
                M._last_build_type = modes[primary.mode] or primary.mode
                M._last_xmake = { root = root, mode = primary.mode, exe = primary.exe, dirs = primary.dirs }
                if #targets > 1 and primary.name:lower() == vim.fn.fnamemodify(root, ":t"):lower() then
                    M._last_xmake.run_target = primary.name
                end
            else
                M._last_xmake = nil
            end
            return finish(0)
        end
        output.append(nil, { "Deploying Qt: " .. target.exe, "" })
        local started = run_qt_deploy_if_available(target.exe, target.mode, {
            tool = target.tool,
            vc = target.vc,
            append = output.append,
            done = function(code)
                if code ~= 0 then return finish(code) end
                require("qt-assistant.core.deploy_dlls")(target, root, output, function(status)
                    if status ~= 0 then return finish(status) end
                    deploy(index + 1)
                end)
            end,
        })
        if not started then finish(-1) end
    end
    local function collect(_, data)
        for _, line in ipairs(data or {}) do
            local exe, mode, qt, vc, name, dirs = line:gsub("%s+$", ""):match("^QTEXE|([^|]+)|([^|]*)|([^|]*)|([^|]*)|([^|]+)|(.*)$")
            if exe and exe:lower():match("%.exe$") then
                local tool = qt ~= "" and vim.fs.joinpath(qt, "bin", "windeployqt.exe") or nil
                table.insert(targets, { exe = exe, mode = mode, name = name, dirs = dirs, tool = tool, vc = vc ~= "" and vc or nil })
            elseif line ~= "" then
                output.append(nil, { line, "" })
            end
        end
    end
    start_logged_job({ xmake, "lua", "-c", query }, {
        cwd = root,
        stdout_buffered = true,
        on_exit = function(_, code)
            vim.schedule(function()
                if code ~= 0 then return finish(code) end
                local project = vim.fn.fnamemodify(root, ":t"):lower()
                table.sort(targets, function(a, b)
                    local x, y = a.name:lower(), b.name:lower()
                    if x == y then return a.exe < b.exe end
                    return x == project or (y ~= project and x < y)
                end)
                deploy(1)
            end)
        end,
    }, { append = collect })
end

-- Export after uic/moc have produced the generated headers. Keep this independent
-- of runtime deployment so clangd works for libraries and non-Windows builds too.
local function export_xmake_database(xmake, root, output, done)
    local db = vim.fs.joinpath(root, "compile_commands.json")
    local function finish(ok)
        if not ok then
            vim.notify("XMake 未能刷新 compile_commands.json，请查看构建输出", vim.log.levels.WARN)
        end
        done(ok)
    end
    local stat = vim.uv.fs_lstat(db)
    if stat and stat.type ~= "file" then
        output.append(nil, { "Skipping non-regular file: " .. db, "" })
        return finish(false)
    end
    output.append(nil, { "Exporting " .. db, "" })
    start_logged_job({ xmake, "project", "-k", "compile_commands", "--lsp=clangd" }, {
        cwd = root,
        on_exit = function(_, code)
            vim.schedule(function()
                finish(code == 0 and vim.fn.getfsize(db) > 2)
            end)
        end,
    }, output)
end

-- Ask XMake which mode the project was last configured with.
-- Prints "QTMODE|<mode>"; fails (or prints no marker) when never configured.
local XMAKE_MODE_QUERY = [[
    import("core.project.config")
    config.load()
    print("QTMODE|" .. tostring(config.get("mode") or ""))
]]

function M.build_with_xmake_async(project_root, build_type, opts)
    opts = opts or {}
    local system = require('qt-assistant.core.system')
    local xmake_path = system.find_executable("xmake")
    if not xmake_path then
        local output = open_build_output()
        output.append(nil, { "未找到 xmake。请检查 PATH 或参阅 https://xmake.io 安装。", "" })
        output.fail("xmake 启动", -1)
        if opts.on_failure then
            opts.on_failure(-1)
        end
        return
    end

    M._last_xmake = nil
    local desired = M.xmake_mode(build_type)
    local output = open_build_output()

    local function start_build()
        vim.notify("⚙️  Building with xmake in " .. desired .. " mode...", vim.log.levels.INFO)
        start_logged_job(M.xmake_build_argv(xmake_path, project_root), {
            cwd = project_root,
            on_exit = function(_, exit_code)
                vim.schedule(function()
                    if exit_code == 0 then
                        export_xmake_database(xmake_path, project_root, output, function(exported)
                            deploy_xmake_outputs(xmake_path, project_root, output, function(code)
                                if code ~= 0 then
                                    output.append(nil, { "", "Build succeeded, runtime deployment failed.", "" })
                                    vim.notify("Build succeeded, runtime deployment failed. See build output.", vim.log.levels.ERROR)
                                    if opts.on_failure then opts.on_failure(code) end
                                    return
                                end
                                if exported then output.close() end
                                vim.notify("Build completed successfully!", vim.log.levels.INFO)
                                if opts.on_success then opts.on_success() end
                            end)
                        end)
                    else
                        output.fail("xmake 构建", exit_code)
                        if opts.on_failure then
                            opts.on_failure(exit_code)
                        end
                    end
                end)
            end
        }, output)
    end

    -- Align the project with the selected build mode before compiling.
    local function start_config()
        output.append(nil, { "$ xmake f -m " .. desired, "" })
        start_logged_job(M.xmake_config_argv(xmake_path, project_root, desired), {
            cwd = project_root,
            on_exit = function(_, exit_code)
                vim.schedule(function()
                    if exit_code == 0 then
                        start_build()
                    else
                        output.fail("xmake 配置", exit_code)
                        if opts.on_failure then
                            opts.on_failure(exit_code)
                        end
                    end
                end)
            end
        }, output)
    end

    -- Skip the reconfigure step when the project already targets this mode.
    local configured
    local function collect(_, data)
        for _, line in ipairs(data or {}) do
            configured = line:gsub("%s+$", ""):match("^QTMODE|(.*)$") or configured
        end
    end
    start_logged_job({ xmake_path, "lua", "-c", XMAKE_MODE_QUERY }, {
        cwd = project_root,
        stdout_buffered = true,
        on_exit = function(_, exit_code)
            vim.schedule(function()
                if exit_code == 0 and configured == desired then
                    start_build()
                else
                    start_config()
                end
            end)
        end
    }, { append = collect })
end

function M.clean_project()
    vim.schedule(function()
        local system = require('qt-assistant.core.system')
        local build_system = M.detect_build_system()
        local project_root = get_config().project_root
        local build_dir = require("qt-assistant.core.project_layout").build_dir(project_root, build_system)
        if not build_system then
            vim.notify("❌ No build system detected (CMakeLists.txt, *.pro, or xmake.lua)", vim.log.levels.ERROR)
            return
        end

        local cmd, cwd
        if build_system == "cmake" then
            local cmake_path = system.find_executable("cmake")
            if not cmake_path then
                vim.notify("❌ CMake not found. Please install CMake.", vim.log.levels.ERROR)
                return
            end
            if vim.fn.isdirectory(build_dir) ~= 1 then
                vim.notify("Nothing to clean (no build directory).", vim.log.levels.INFO)
                return
            end
            cmd = M.cmake_clean_argv(cmake_path, build_dir)
            cwd = project_root
        elseif build_system == "qmake" then
            local make_tool = system.find_executable("mingw32-make")
                or system.find_executable("nmake")
                or system.find_executable("make")
            if not make_tool then
                vim.notify("❌ No make tool found to clean the qmake build.", vim.log.levels.ERROR)
                return
            end
            if vim.fn.filereadable(build_dir .. "/Makefile") ~= 1
                and vim.fn.filereadable(build_dir .. "/Makefile.Release") ~= 1
                and vim.fn.filereadable(build_dir .. "/Makefile.Debug") ~= 1 then
                vim.notify("Nothing to clean (no qmake Makefile).", vim.log.levels.INFO)
                return
            end
            cmd = { make_tool, "clean" }
            cwd = build_dir
        else
            local xmake_path = system.find_executable("xmake")
            if not xmake_path then
                vim.notify("❌ xmake not found. Install it from https://xmake.io", vim.log.levels.ERROR)
                return
            end
            cmd = M.xmake_clean_argv(xmake_path, project_root)
            cwd = project_root
        end

        vim.notify("🧹 Cleaning project (" .. build_system .. ")...", vim.log.levels.INFO)
        vim.fn.jobstart(cmd, {
            cwd = cwd,
            on_exit = function(_, exit_code)
                vim.schedule(function()
                    if exit_code == 0 then
                        vim.notify("✅ Clean completed", vim.log.levels.INFO)
                    else
                        vim.notify("❌ Clean failed (exit code: " .. exit_code .. ")", vim.log.levels.ERROR)
                    end
                end)
            end
        })
    end)
end

function M.show_build_status()
    local project_root = get_config().project_root
    local build_system = M.detect_build_system() or "none"
    local exe = M.find_project_executable()
    local lines = {
        "Qt build status",
        "Project: " .. project_root,
        "Build system: " .. build_system,
        "Selected mode: " .. build_mode.get(project_root),
        "Last build type: " .. tostring(M._last_build_type or "n/a"),
        "Build directory: " .. require("qt-assistant.core.project_layout").build_dir(project_root, build_system),
        "Executable: " .. (exe or "not found"),
    }
    require("qt-assistant.ui").show_info_window(lines)
    return lines
end

return M
