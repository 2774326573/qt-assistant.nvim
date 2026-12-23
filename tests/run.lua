-- Headless checks for qt-assistant.nvim.
-- Covers module load, user commands, keymap/callback resolution, and build-system detection.

local failures = {}
local passed = 0

local function check(name, fn)
    local ok, err = pcall(fn)
    if ok then
        passed = passed + 1
        io.stdout:write('ok   ' .. name .. '\n')
    else
        table.insert(failures, name .. ': ' .. tostring(err))
        io.stderr:write('FAIL ' .. name .. ': ' .. tostring(err) .. '\n')
    end
end

local function eq(actual, expected, msg)
    if actual ~= expected then
        error((msg or 'values differ') .. '\n  expected: ' .. vim.inspect(expected) .. '\n  actual:   ' .. vim.inspect(actual), 2)
    end
end

local function truthy(value, msg)
    if not value then
        error(msg or 'expected truthy value', 2)
    end
end

local root = vim.fn.getcwd()
local function read_source(path)
    local lines = vim.fn.readfile(root .. '/' .. path)
    if not lines or #lines == 0 then
        error('unable to read ' .. path)
    end
    return table.concat(lines, '\n')
end

local REQUIRED_MODULES = {
    'qt-assistant',
    'qt-assistant.core.build_manager',
    'qt-assistant.core.build_mode',
    'qt-assistant.core.events_manager',
    'qt-assistant.core.widgets',
    'qt-assistant.core.cmake',
    'qt-assistant.core.config',
    'qt-assistant.core.class',
    'qt-assistant.core.debug',
    'qt-assistant.core.designer',
    'qt-assistant.core.file_manager',
    'qt-assistant.core.history',
    'qt-assistant.core.lsp',
    'qt-assistant.core.project_layout',
    'qt-assistant.core.project_manager',
    'qt-assistant.core.scripts',
    'qt-assistant.core.system',
    'qt-assistant.core.templates',
    'qt-assistant.ui',
}

-- Every user command must resolve to these real functions.
local COMMAND_TARGETS = {
    QtWidgetTree = { { 'qt-assistant.core.widgets', 'show_tree' } },
    QtPreviewClose = { { 'qt-assistant.core.widget_window', 'stop' } },
    QtPreviewStatus = { { 'qt-assistant.core.widget_window', 'status' } },
    QtTemplatesOpenCustomDir = { { 'qt-assistant.core.config', 'get' } },
    QtDoctor = { { 'qt-assistant.core.system', 'get_os' } },
    QtSettings = { { 'qt-assistant.ui.settings', 'open' } },
    QtWizard = { { 'qt-assistant.ui.settings', 'open' } },
    QtProfiles = { { 'qt-assistant.ui.settings', 'open' } },
    QtReference = { { 'qt-assistant.ui.reference', 'open' } },
    QtGuide = { { 'qt-assistant.ui.guide', 'open' } },
    QtAssistant = { { 'qt-assistant', 'show_main_interface' } },
    QtNewProject = {
        { 'qt-assistant.core.project_manager', 'new_project' },
        { 'qt-assistant.core.project_manager', 'new_project_interactive' },
        { 'qt-assistant.core.project_manager', 'new_project_interactive_preset' },
    },
    QtSelectBuildSystem = {
        { 'qt-assistant.core.project_layout', 'choose_backend' },
    },
    QtSelectBuildMode = {
        { 'qt-assistant.core.build_mode', 'select' },
    },
    QtEvents = {
        { 'qt-assistant.core.events_manager', 'show' },
    },
    QtCheckConnections = {
        { 'qt-assistant.core.events_manager', 'check' },
    },
    QtCheckMetaTypes = {
        { 'qt-assistant.core.events_manager', 'check_metatypes' },
    },
    QtDisconnect = {
        { 'qt-assistant.core.events_manager', 'disconnect' },
    },
    QtJumpToSlot = {
        { 'qt-assistant.core.events_manager', 'jump_to_slot' },
    },
    QtLocateControl = {
        { 'qt-assistant.core.events_manager', 'locate_control' },
    },
    QtInsertWidget = {
        { 'qt-assistant.core.widgets', 'insert' },
    },
    QtWidgets = {
        { 'qt-assistant.core.widgets', 'show' },
    },
    QtWidgetProperties = {
        { 'qt-assistant.core.widgets', 'properties' },
    },
    QtNewWidget = {
        { 'qt-assistant', 'create_class_interactive' },
        { 'qt-assistant', 'create_class' },
    },
    QtOpenProject = {
        { 'qt-assistant', 'open_project' },
        { 'qt-assistant', 'open_project_interactive' },
    },
    QtAddModule = {
        { 'qt-assistant.core.project_manager', 'add_module' },
        { 'qt-assistant.core.project_manager', 'add_module_interactive' },
        { 'qt-assistant.core.project_manager', 'get_available_module_types' },
    },
    QtConnect = { { 'qt-assistant.core.connections', 'pick' } },
    QtNewUi = {
        { 'qt-assistant', 'create_new_ui' },
        { 'qt-assistant', 'create_new_ui_interactive' },
    },
    QtEditUi = {
        { 'qt-assistant', 'edit_ui_file' },
        { 'qt-assistant.core.designer', 'select_ui_file_to_open' },
    },
    QtDesigner = { { 'qt-assistant', 'open_designer' } },
    QtDocs = { { 'qt-assistant.core.docset', 'show' } },
    QtCreateClass = {
        { 'qt-assistant', 'create_class' },
        { 'qt-assistant', 'create_class_from_ui' },
        { 'qt-assistant', 'create_class_interactive' },
    },
    QtBuild = { { 'qt-assistant', 'build_project' }, { 'qt-assistant.core.build_manager', 'build_project' } },
    QtOutput = { { 'qt-assistant.core.run_output', 'show' } },
    QtStop = { { 'qt-assistant.core.run_output', 'stop' } },
    QtRestart = { { 'qt-assistant.core.run_output', 'restart' } },
    QtRunStatus = { { 'qt-assistant.core.run_output', 'show_status' } },
    QtRun = { { 'qt-assistant', 'run_project' }, { 'qt-assistant.core.build_manager', 'run_project' } },
    QtClean = { { 'qt-assistant', 'clean_project' }, { 'qt-assistant.core.build_manager', 'clean_project' } },
    QtInstall = { { 'qt-assistant', 'install_project' }, { 'qt-assistant.core.build_manager', 'install_project' } },
    QtPackage = { { 'qt-assistant', 'package_project' }, { 'qt-assistant.core.build_manager', 'package_project' } },
    QtCMakePresets = { { 'qt-assistant.core.cmake', 'generate_cmake_presets' } },
    QtBuildPreset = {
        { 'qt-assistant.core.cmake', 'build_with_preset' },
        { 'qt-assistant.core.cmake', 'get_available_presets' },
    },
    QtCMakeFormat = { { 'qt-assistant.core.cmake', 'format_cmake_file' } },
    QtCMakeBackup = { { 'qt-assistant.core.cmake', 'backup_cmake_file' } },
    QtDebug = { { 'qt-assistant', 'debug_application' }, { 'qt-assistant.core.debug', 'debug_application' } },
    QtDebugAttach = { { 'qt-assistant', 'attach_to_process' }, { 'qt-assistant.core.debug', 'attach_to_process' } },
    QtDebugStatus = { { 'qt-assistant', 'show_debug_status' }, { 'qt-assistant.core.debug', 'show_debug_status' } },
    QtDebugSetup = { { 'qt-assistant.core.debug', 'setup_debugging' }, { 'qt-assistant.core.debug', 'init' } },
    QtScripts = {
        { 'qt-assistant.ui', 'show_script_manager' },
        { 'qt-assistant.core.scripts', 'get_available_scripts' },
        { 'qt-assistant.core.scripts', 'run_script' },
        { 'qt-assistant.core.scripts', 'edit_script' },
        { 'qt-assistant.core.scripts', 'init_scripts_directory' },
        { 'qt-assistant.core.scripts', 'show_script_status' },
    },
    QtHelp = { { 'qt-assistant', 'show_help' } },
    QtGenerateDoc = { { 'qt-assistant', 'generate_documentation' } },
    QtThirdPartyList = { { 'qt-assistant.core.third_party', 'command' } },
    QtRemoveThirdParty = { { 'qt-assistant.core.third_party', 'command' } },
    QtThirdPartySync = { { 'qt-assistant.core.third_party', 'command' } },
    QtThirdPartyDoctor = { { 'qt-assistant.core.third_party', 'command' } },
    QtAddThirdParty = { { 'qt-assistant', 'add_third_party_library' } },
    QtCreateThirdPartyCMake = { { 'qt-assistant', 'create_third_party_cmake' } },
    QtThirdPartyDoc = { { 'qt-assistant', 'generate_third_party_doc' } },
    QtTemplatesReload = { { 'qt-assistant.core.templates', 'load_builtin_templates' } },
	QtTemplatesOpenCustomDir = { { 'qt-assistant.core.config', 'get' } },
QtDoctor = {
        { 'qt-assistant.core.system', 'get_os' },
        { 'qt-assistant.core.system', 'find_executable' },
        { 'qt-assistant.core.config', 'get_vcpkg_toolchain_file' },
        { 'qt-assistant.core.build_manager', 'detect_build_system' },
    },
}

local KEYMAP_FUNCTIONS = {
    'show_main_interface',
    'new_project_interactive',
    'new_project_quick',
    'open_project_interactive',
    'open_designer',
    'create_new_ui_interactive',
    'create_class_interactive',
    'create_class_from_current_ui',
    'create_class_from_ui_file',
    'build_project',
    'run_project',
    'quick_build_and_run',
    'build_with_std',
    'debug_application',
    'attach_to_process',
    'show_current_config',
    'select_cxx_standard',
    'reconfigure_project',
    'find_and_open_ui',
}

local function function_exists(module_name, fn_name)
    local ok, mod = pcall(require, module_name)
    if not ok then
        error('module missing: ' .. module_name .. ' (' .. tostring(mod) .. ')')
    end
    if type(mod[fn_name]) ~= 'function' then
        error(module_name .. '.' .. fn_name .. ' is ' .. type(mod[fn_name]))
    end
end

local function install_window_fallback()
    local original_open = vim.api.nvim_open_win
    vim.api.nvim_open_win = function(buf, enter, config)
        config = vim.tbl_extend('force', {}, config or {})
        local max_h = math.max(1, (vim.o.lines or 24) - 2)
        local max_w = math.max(1, (vim.o.columns or 80) - 2)
        config.height = math.max(1, math.min(config.height or max_h, max_h))
        config.width = math.max(1, math.min(config.width or max_w, max_w))
        config.row = math.max(0, config.row or 0)
        config.col = math.max(0, config.col or 0)
        local ok, win_or_err = pcall(original_open, buf, enter, config)
        if ok then
            return win_or_err
        end
        return vim.api.nvim_get_current_win()
    end
    return original_open
end

local function resolve_calls(source, label)
    local loaded = {}
    local function mod(name)
        if not loaded[name] then
            local ok, value = pcall(require, name)
            if not ok then
                error(label .. ' failed to load ' .. name .. ': ' .. tostring(value))
            end
            loaded[name] = value
        end
        return loaded[name]
    end

    for module_name, fn_name in source:gmatch("require%s*%(%s*['\"]([^'\"]+)['\"]%s*%)%.([%w_]+)%s*%(") do
        function_exists(module_name, fn_name)
        mod(module_name)
    end

    local aliases = {}
    for name, module_name in source:gmatch("local%s+([%w_]+)%s*=%s*require%s*%(%s*['\"]([^'\"]+)['\"]%s*%)") do
        aliases[name] = module_name
    end
    local pos = 1
    while true do
        local start_at, end_at, alias, fn_name = source:find("([%w_]+)%.([%w_]+)%s*%(", pos)
        if not start_at then
            break
        end
        local prev = start_at > 1 and source:sub(start_at - 1, start_at - 1) or ''
        if not prev:match('[%w_%.]') then
            local module_name = aliases[alias]
            if module_name then
                function_exists(module_name, fn_name)
            end
        end
        pos = end_at + 1
    end
end

local function temp_dir(name)
    local dir = vim.fn.tempname() .. '-' .. name
    vim.fn.mkdir(dir, 'p')
    return dir
end

local function write_file(path, lines)
    vim.fn.mkdir(vim.fn.fnamemodify(path, ':h'), 'p')
    vim.fn.writefile(lines, path)
end

check('required modules exist', function()
    for _, name in ipairs(REQUIRED_MODULES) do
        local ok, mod = pcall(require, name)
        if not ok then
            error('failed to require ' .. name .. ': ' .. tostring(mod))
        end
        if type(mod) ~= 'table' then
            error(name .. ' did not return a table')
        end
    end
end)

check('debug API is present', function()
    local debug_mod = require('qt-assistant.core.debug')
    for _, fn_name in ipairs({ 'init', 'setup_debugging', 'debug_application', 'attach_to_process', 'show_debug_status', 'inspect_toolchain', 'launch_config' }) do
        eq(type(debug_mod[fn_name]), 'function', fn_name)
    end
    local missing = debug_mod.dap_status()
    eq(missing, false)
end)

check('debugger preference prefers codelldb then gdb on Windows', function()
    local debug_mod = require('qt-assistant.core.debug')
    local report = debug_mod.inspect_toolchain('windows', function(name)
        if name == 'cdb' then
            return 'C:/cdb.exe'
        elseif name == 'gdb' then
            return 'C:/gdb.exe'
        elseif name == 'codelldb' then
            return 'C:/codelldb.exe'
        end
        return nil
    end)
    eq(report.selected, 'codelldb')
    eq(report.cdb, 'C:/cdb.exe')
    eq(report.dap_capable, true)

    local cdb_only = debug_mod.inspect_toolchain('windows', function(name)
        if name == 'cdb' then
            return 'C:/cdb.exe'
        end
        return nil
    end)
    eq(cdb_only.selected, nil)
    eq(cdb_only.dap_capable, false)
    eq(cdb_only.cdb, 'C:/cdb.exe')
end)

check('linux prefers gdb over codelldb', function()
    local debug_mod = require('qt-assistant.core.debug')
    local report = debug_mod.inspect_toolchain('linux', function(name)
        if name == 'gdb' or name == 'codelldb' then
            return '/usr/bin/' .. name
        end
        return nil
    end)
    eq(report.selected, 'gdb')
    local launch = debug_mod.launch_config('gdb', '/tmp/demo')
    eq(launch.type, 'gdb')
    eq(launch.request, 'launch')
    eq(launch.setupCommands[1].text, '-enable-pretty-printing')
    local lldb = debug_mod.launch_config('lldb', '/tmp/demo')
    eq(lldb.setupCommands, nil)
end)

check('Qt debug finds the CMake project binary when the folder has a different name', function()
    local project = temp_dir('cmake-project-folder')
    local exe = require('qt-assistant.core.system').get_os() == 'windows' and 'QtProbe.exe' or 'QtProbe'
    local program = project .. '/build/Debug/' .. exe
    write_file(project .. '/CMakeLists.txt', { 'project(QtProbe)' })
    write_file(project .. '/build/CMakeCache.txt', { 'CMAKE_PROJECT_NAME:STATIC=QtProbe' })
    write_file(program, { 'test binary' })
    require('qt-assistant.core.config').setup({ project_root = project, enable_default_keymaps = false })
    eq(require('qt-assistant.core.debug').resolve_program('Debug'), program)
end)

check('QtDebug rejects a CMake release artifact when requesting Debug', function()
    local dir = temp_dir('dap-wrong-mode')
    local suffix = vim.fn.has('win32') == 1 and '.exe' or ''
    local project = vim.fs.basename(dir)
    write_file(dir .. '/CMakeLists.txt', {'project(' .. project .. ')'})
    write_file(dir .. '/build/CMakeCache.txt', {'CMAKE_BUILD_TYPE:STRING=Release'})
    local program = dir .. '/build/' .. project .. suffix
    write_file(program, {})
    local config = require('qt-assistant.core.config')
    local original = config.get().project_root
    config.update_project_root(dir)
    local ok, err = pcall(function()
        local debug = require('qt-assistant.core.debug')
        eq(debug.resolve_program('Debug'), nil)
        eq(debug.resolve_program('Release'), program)
    end)
    config.update_project_root(original)
    if not ok then error(err) end
end)

check('registered commands resolve to real functions', function()
    vim.g.loaded_qt_assistant = nil
    vim.cmd('runtime plugin/qt-assistant.lua')
    local defined = vim.api.nvim_get_commands({})
    local seen = 0
    for name in pairs(COMMAND_TARGETS) do
        seen = seen + 1
        if not defined[name] then
            error('user command is not registered: ' .. name)
        end
        for _, target in ipairs(COMMAND_TARGETS[name]) do
            function_exists(target[1], target[2])
        end
    end
    truthy(seen >= 26, 'expected at least 26 commands, mapped ' .. seen)
    local source = read_source('plugin/qt-assistant.lua')
    for name in source:gmatch("nvim_create_user_command%s*%(%s*['\"](Qt[%w_]+)['\"]") do
        if not COMMAND_TARGETS[name] then
            error('registered command has no function target in the test map: ' .. name)
        end
    end
end)

check('command, keymap, and UI callbacks resolve', function()
    resolve_calls(read_source('plugin/qt-assistant.lua'), 'plugin')
    resolve_calls(read_source('lua/qt-assistant.lua'), 'qt-assistant')
    resolve_calls(read_source('lua/qt-assistant/ui/init.lua'), 'ui')

    local qa = require('qt-assistant')
    local source = read_source('lua/qt-assistant.lua')
    local body = source:match('function M%.setup_keymaps%(%)(.-)\nfunction M%.quick_build_and_run')
    truthy(body, 'setup_keymaps body was not found')
    local seen = {}
    for fn_name in body:gmatch('M%.([%w_]+)%s*%(') do
        seen[fn_name] = true
        eq(type(qa[fn_name]), 'function', 'keymap calls missing qt-assistant.' .. fn_name)
    end
    for _, fn_name in ipairs(KEYMAP_FUNCTIONS) do
        if not seen[fn_name] then
            error('documented keymap function is not referenced by setup_keymaps: ' .. fn_name)
        end
    end

    local ui = require('qt-assistant.ui')
    local ui_source = read_source('lua/qt-assistant/ui/init.lua')
    for fn_name in ui_source:gmatch('M%.([%w_]+)%s*%(') do
        eq(type(ui[fn_name]), 'function', 'ui callback missing qt-assistant.ui.' .. fn_name)
    end
end)

check('build system detection prefers cmake, then qmake, then xmake', function()
    local config = require('qt-assistant.core.config')
    local build_manager = require('qt-assistant.core.build_manager')
    local base = temp_dir('detect')

    local function detect(dir, preference)
        config.setup({
            project_root = dir,
            build_system = preference or 'auto',
            enable_default_keymaps = false,
            vcpkg = { enabled = false },
        })
        return build_manager.detect_build_system(dir)
    end

    local empty = base .. '/empty'
    vim.fn.mkdir(empty, 'p')
    eq(detect(empty), nil)

    local cmake_dir = base .. '/cmake'
    write_file(cmake_dir .. '/CMakeLists.txt', { 'cmake_minimum_required(VERSION 3.16)', 'project(Demo)' })
    eq(detect(cmake_dir), 'cmake')

    local qmake_dir = base .. '/qmake'
    write_file(qmake_dir .. '/demo.pro', { 'QT += core', 'TARGET = demo' })
    eq(detect(qmake_dir), 'qmake')

    local xmake_dir = base .. '/xmake'
    write_file(xmake_dir .. '/xmake.lua', { 'target("demo")', '    add_rules("qt.console")' })
    eq(detect(xmake_dir), 'xmake')

    local both = base .. '/both'
    write_file(both .. '/CMakeLists.txt', { 'project(Both)' })
    write_file(both .. '/xmake.lua', { 'target("both")' })
    write_file(both .. '/both.pro', { 'QT += core' })
    eq(detect(both, 'auto'), 'cmake', 'auto detection must keep cmake ahead of qmake and xmake')
    eq(detect(both, 'xmake'), 'xmake')
    eq(detect(both, 'qmake'), 'qmake')
    eq(detect(cmake_dir, 'xmake'), 'cmake', 'missing xmake.lua falls back to the file that exists')

    local project_manager = require('qt-assistant.core.project_manager')
    eq(project_manager.detect_project_type(xmake_dir), 'xmake')
    eq(project_manager.detect_project_type(cmake_dir), 'cmake')
    eq(project_manager.detect_project_type(qmake_dir), 'qmake')
end)

check('interactive Qt creation uses the selected build files', function()
    local project_manager = require('qt-assistant.core.project_manager')
    local base = temp_dir('build-system-template')
    local original_input, original_select = vim.ui.input, vim.ui.select
    local cases = {
        { name = 'CMakeOnly', choice = 1, cmake = 1, xmake = 0 },
        { name = 'XmakeOnly', choice = 2, cmake = 0, xmake = 1 },
        { name = 'Both', choice = 3, cmake = 1, xmake = 1 },
        { name = 'Cancelled', cmake = 0, xmake = 0 },
    }
    local ok, err = pcall(function()
        for _, case in ipairs(cases) do
            local picker_shown = false
            vim.ui.input = function(_, done) done(base) end
            vim.ui.select = function(items, opts, done)
                if opts.prompt:lower():find('build system', 1, true) then
                    picker_shown = true
                    eq(#items, 3)
                    done(case.choice and items[case.choice], case.choice)
                else
                    local index = opts.prompt:find('C++', 1, true) and 3 or (case.choice == 2 and 2 or 1)
                    done(items[index], index)
                end
            end
            project_manager.new_project_interactive_preset(case.name, 'console_app')
            truthy(picker_shown, 'the project wizard must ask for a build system')
            local dir = base .. '/' .. case.name
            eq(vim.fn.filereadable(dir .. '/CMakeLists.txt'), case.cmake)
            eq(vim.fn.filereadable(dir .. '/xmake.lua'), case.xmake)
            if case.choice == 2 then
                eq(vim.fn.filereadable(dir .. '/app/tests/test_basic.cpp'), 1)
                eq(vim.fn.filereadable(dir .. '/app/tests/CMakeLists.txt'), 0)
            end
            eq(vim.fn.isdirectory(dir), case.choice and 1 or 0)
        end
    end)
    vim.ui.input, vim.ui.select = original_input, original_select
    if not ok then error(err) end
end)

check('QtBuild selects a backend for the current project and lets the user cancel', function()
    local dir = temp_dir('build-system-picker')
    local single = temp_dir('build-system-single')
    for _, project in ipairs({ dir, single }) do
        write_file(project .. '/CMakeLists.txt', { 'project(Demo)' })
    end
    write_file(dir .. '/xmake.lua', { 'target("Demo")' })
    write_file(dir .. '/build/CMakeCache.txt', { 'CMAKE_PROJECT_NAME:STATIC=Demo' })
    local os = require('qt-assistant.core.system').get_os()
    local os_dir = ({ windows = 'windows', macos = 'macosx', linux = 'linux' })[os] or 'linux'
    local suffix = os == 'windows' and '.exe' or ''
    local cmake_exe = dir .. '/build/Debug/Demod' .. suffix
    local xmake_exe = dir .. '/build/' .. os_dir .. '/x86_64/debug/Demo' .. suffix
    write_file(cmake_exe, { '' })
    write_file(xmake_exe, { '' })
    local config = require('qt-assistant.core.config')
    local manager = require('qt-assistant.core.build_manager')
    local original_cmake, original_xmake, original_select = manager.build_with_cmake_async, manager.build_with_xmake_async, vim.ui.select
    local builds, picks = {}, 0
    local chosen = 2
    manager.build_with_cmake_async = function() builds[#builds + 1] = 'cmake' end
    manager.build_with_xmake_async = function() builds[#builds + 1] = 'xmake' end
    vim.ui.select = function(items, _, done)
        picks = picks + 1
        done(chosen and items[chosen], chosen)
    end
    local ok, err = pcall(function()
        config.setup({ project_root = dir })
        vim.cmd.QtBuild()
        truthy(vim.wait(1000, function() return #builds == 1 end))
        eq(builds[1], 'xmake')
        eq(manager.detect_build_system(dir), 'xmake')
        eq(manager.find_project_executable('Debug'), xmake_exe)
        eq(manager.detect_build_system(single), 'cmake')
        chosen = nil
        vim.cmd.QtBuild()
        vim.wait(50, function() return false end)
        eq(#builds, 1, 'cancelling must not start a build')
        chosen = 1
        vim.cmd.QtBuild()
        truthy(vim.wait(1000, function() return #builds == 2 end))
        eq(builds[2], 'cmake')
        eq(manager.find_project_executable('Debug'), cmake_exe)
        config.setup({ project_root = single })
        vim.cmd.QtBuild()
        truthy(vim.wait(1000, function() return #builds == 3 end))
        eq(builds[3], 'cmake')
        eq(picks, 3, 'single-backend projects should build without a prompt')
        config.setup({ project_root = dir, build_system = 'xmake' })
        vim.cmd.QtBuild()
        truthy(vim.wait(1000, function() return #builds == 4 end))
        eq(builds[4], 'xmake')
        eq(picks, 3, 'an explicit build system should take priority')
    end)
    manager.build_with_cmake_async, manager.build_with_xmake_async, vim.ui.select = original_cmake, original_xmake, original_select
    if not ok then error(err) end
end)

check('QtDebug picks the selected backend and builds a missing xmake Debug executable', function()
    local root = temp_dir('debug-build-system-picker')
    local os = require('qt-assistant.core.system').get_os()
    local os_dir = ({ windows = 'windows', macos = 'macosx', linux = 'linux' })[os] or 'linux'
    local suffix = os == 'windows' and '.exe' or ''
    local xmake_root = root .. '/build/' .. os_dir .. '/x86_64'
    local cmake_program = root .. '/build/Debug/Demod' .. suffix
    local xmake_program = xmake_root .. '/debug/Demo' .. suffix
    write_file(root .. '/CMakeLists.txt', { 'project(Demo)' })
    write_file(root .. '/xmake.lua', { 'target("Demo")' })
    write_file(root .. '/build/CMakeCache.txt', { 'CMAKE_PROJECT_NAME:STATIC=Demo' })
    write_file(cmake_program, { '' })
    write_file(xmake_root .. '/release/Demo' .. suffix, { '' })
    require('qt-assistant.core.config').setup({ project_root = root })

    local manager = require('qt-assistant.core.build_manager')
    local debugger = require('qt-assistant.core.debug')
    local original_build, original_status, original_toolchain, original_select =
        manager.build_with_xmake_async, debugger.dap_status, debugger.toolchain, vim.ui.select
    local launched, builds = {}, {}
    local chosen = 2
    local dap = { adapters = {}, configurations = {}, run = function(opts) launched[#launched + 1] = opts.program end }
    debugger.dap_status = function() return true, dap end
    debugger.toolchain = function() return { selected = 'codelldb', selected_path = '/codelldb' } end
    vim.ui.select = function(items, _, done) done(chosen and items[chosen], chosen) end
    manager.build_with_xmake_async = function(_, build_type, opts)
        builds[#builds + 1] = { build_type, opts.xmake_debug }
        write_file(xmake_program, { '' })
        opts.on_success()
    end

    local ok, err = pcall(function()
        vim.cmd.QtDebug()
        truthy(vim.wait(1000, function() return #launched > 0 end))
        eq(launched[1], xmake_program)
        eq(#builds, 1)
        eq(builds[1][1], 'Debug')
        eq(builds[1][2], true)
        chosen = 1
        vim.cmd.QtDebug()
        eq(launched[2], cmake_program)
        chosen = nil
        vim.cmd.QtDebug()
        eq(#launched, 2, 'cancelling must not launch anything')
        eq(#builds, 1, 'cancelling must not start a build')
    end)
    manager.build_with_xmake_async, debugger.dap_status, debugger.toolchain, vim.ui.select =
        original_build, original_status, original_toolchain, original_select
    if not ok then error(err) end
end)

check('xmake build, clean, install, and run argv', function()
    local build_manager = require('qt-assistant.core.build_manager')
    eq(build_manager.xmake_mode('Debug'), 'debug')
    eq(build_manager.xmake_mode('Release'), 'release')
    eq(build_manager.xmake_mode('RelWithDebInfo'), 'releasedbg')

    local build_cmd = build_manager.xmake_build_argv('/usr/bin/xmake', '/work/demo')
    eq(table.concat(build_cmd, ' '), '/usr/bin/xmake -P /work/demo -y')
    local clean_cmd = build_manager.xmake_clean_argv('/usr/bin/xmake', '/work/demo')
    eq(table.concat(clean_cmd, ' '), '/usr/bin/xmake clean -P /work/demo -y')
    local install_cmd = build_manager.xmake_install_argv('/usr/bin/xmake', '/work/demo', '/opt/demo')
    eq(table.concat(install_cmd, ' '), '/usr/bin/xmake install -P /work/demo -y -o /opt/demo')
    local run_cmd = build_manager.xmake_run_argv('/usr/bin/xmake', '/work/demo')
    eq(table.concat(run_cmd, ' '), '/usr/bin/xmake run -P /work/demo -y')
    eq(table.concat(build_manager.cmake_clean_argv('cmake', '/work/demo/build'), ' '), 'cmake --build /work/demo/build --target clean')
end)

local function dependency_fixture()
    local dir = vim.fs.normalize(temp_dir('local deps'))
    local base = dir .. '/Project'
    write_file(base .. '/xmake.lua', {'includes("app/xmake.lua")', '-- keep user settings'})
    write_file(base .. '/app/xmake.lua', {'target("Demo")'})
    write_file(base .. '/buildscripts/dependencies.lua', {'-- local'})
    write_file(base .. '/CMakeLists.txt', {'project(Demo)', 'add_subdirectory(app)'})
    write_file(base .. '/app/CMakeLists.txt', {'add_executable(Demo main.cpp)'})
    write_file(base .. '/cmake/dependencies.cmake', {'# local'})
    write_file(dir .. '/vendor/include/sample.h', {'int sample();'})
    write_file(dir .. '/vendor/src/sample.cpp', {'int sample(){return 8;}'})
    return require('qt-assistant.core.third_party'),base,dir .. '/vendor'
end

check('third-party wizard copies local source, synchronizes both scripts and retains files on removal',function()
    local deps,base,vendor=dependency_fixture()
    local choose,input,notify=vim.ui.select,vim.ui.input,vim.notify
    local done,msg
    local ok,err=pcall(function()
        vim.notify=function(s) done=true; msg=s end
        vim.ui.input=function(opts,cb) cb(opts.completion and vendor or 'sample') end
        vim.ui.select=function(items,opts,cb)
            cb((items[1]=='包管理器' or items[1]=='引用原目录') and items[2] or items[1])
        end
        deps.wizard(base)
        truthy(vim.wait(3000,function()return done end),msg)
        eq(#deps.load(base),1,msg)
        local path=base..'/third_party/sample/src/sample.cpp'
        eq(vim.fn.filereadable(path),1)
        truthy(table.concat(vim.fn.readfile(base..'/CMakeLists.txt')):find('target_link_libraries(Demo PRIVATE sample)',1,true))
        truthy(table.concat(vim.fn.readfile(base..'/xmake.lua')):find('add_deps("sample")',1,true))
        eq(#deps.doctor(base),0)
        deps.remove(base,'sample')
        eq(#deps.load(base),0)
        eq(vim.fn.filereadable(path),1)
        eq(#vim.fn.readfile(base..'/xmake.lua'),2)
        eq(vim.fn.readfile(base..'/xmake.lua')[2],'-- keep user settings')
    end)
    vim.ui.select,vim.ui.input,vim.notify=choose,input,notify
    if not ok then error(err) end
end)

check('third-party wizard accepts all available targets without another selection',function()
    local deps,base,vendor=dependency_fixture()
    write_file(base..'/modules/core/xmake.lua', {'target("core")'})
    write_file(base..'/modules/core/CMakeLists.txt', {'add_library(core STATIC core.cpp)'})
    local choose,input,notify=vim.ui.select,vim.ui.input,vim.notify
    local done,msg
    local ok,err=pcall(function()
        vim.notify=function(s) done=true; msg=s end
        vim.ui.input=function(opts,cb) cb(opts.completion and vendor or 'hdr') end
        vim.ui.select=function(items,opts,cb)
            if items[1]=='包管理器' then cb(items[4])
            elseif items[1]=='完成选择' then cb(items[2])
            else cb(items[1]) end
        end
        deps.wizard(base)
        truthy(vim.wait(3000,function()return done end),msg)
        eq(#deps.load(base)[1].targets,2)
        eq(#deps.doctor(base),0)
    end)
    vim.ui.select,vim.ui.input,vim.notify=choose,input,notify
    if not ok then error(err) end
end)

check('third-party sync stays stable at scale and invalid changes leave both scripts intact',function()
    local deps,base,vendor=dependency_fixture()
    local list={}
    for i=1,256 do
        list[i]={name='lib'..i,path=vendor,kind='header',targets={'Demo'}}
    end
    local function snapshot()
        local files={}
        for _,rel in ipairs({'xmake.lua','CMakeLists.txt','third_party/dependencies.json'}) do
            table.insert(files,vim.fn.sha256(table.concat(vim.fn.readfile(base..'/'..rel,'b'),'\n')))
        end
        return table.concat(files)
    end
    deps.sync(base,list)
    local initial=snapshot()
    for _=1,4 do deps.sync(base); eq(snapshot(),initial) end
    for _,entry in ipairs({
        {name='LIB1',kind='package',targets={'Demo'}},
        {name='no',kind='package',targets={'Missing'}},
        {name='missing',path=vendor,kind='binary',lib='lib/no.lib',targets={'Demo'}},
        {name='unsafe"',kind='package',targets={'Demo'}},
    }) do
        eq(pcall(deps.add,base,entry),false)
        eq(snapshot(),initial)
    end
    write_file(base..'/third_party/dependencies.json',{'{bad'})
    local bad=snapshot()
    eq(pcall(deps.sync,base),false)
    eq(snapshot(),bad)
end)

check('third-party sync rolls back after a failed replacement and reports missing DLLs',function()
    local deps,base,vendor=dependency_fixture()
    write_file(vendor..'/lib/sample.lib',{'import'})
    write_file(vendor..'/bin/sample.dll',{'runtime'})
    local entry={name='sample',kind='binary',lib='lib/sample.lib',dll='bin/sample.dll',path=vendor,targets={'Demo'}}
    local rename=vim.uv.fs_rename
    local count=0
    vim.uv.fs_rename=function(...)
        count=count+1
        if count==2 then return nil,'injected failure' end
        return rename(...)
    end
    local ok=pcall(deps.add,base,entry)
    vim.uv.fs_rename=rename
    eq(ok,false)
    eq(count,2)
    eq(#deps.load(base),0)
    eq(#vim.fn.readfile(base..'/xmake.lua'),2)
    eq(#vim.fn.readfile(base..'/CMakeLists.txt'),2)
    deps.add(base,entry)
    vim.fn.delete(vendor..'/bin/sample.dll')
    truthy(deps.doctor(base)[1]:find('sample.dll',1,true))
    deps.remove(base,'sample')
end)

check('dual project switches executable and build tree without reusing the other backend', function()
    local root = vim.fs.normalize(temp_dir('switch-project'))
    local layout = require('qt-assistant.core.project_layout')
    local bm = require('qt-assistant.core.build_manager')
    local name = vim.fs.basename(root)
    local exe = name .. (vim.fn.has('win32') == 1 and '.exe' or '')
    write_file(root .. '/xmake.lua', {'includes("app/xmake.lua")'})
    write_file(root .. '/CMakeLists.txt', {'add_subdirectory(app)'})
    write_file(root .. '/app/CMakeLists.txt', {'add_executable(Demo main.cpp)'})
    write_file(root .. '/app/xmake.lua', {'target("Demo")'})
    write_file(root .. '/buildscripts/dependencies.lua', {'-- packages'})
    write_file(root .. '/cmake/dependencies.cmake', {'# packages'})
    write_file(root .. '/build/' .. exe, {'xmake'})
    write_file(root .. '/out/cmake/bin/Release/' .. exe, {'cmake'})
    require('qt-assistant.core.config').setup({project_root=root, build_system='auto'})
    local original, saved = layout.preference, bm._last_xmake
    bm._last_xmake = {root=root, mode='release', exe=root .. '/build/' .. exe}
    local ok, err = pcall(function()
        for _, backend in ipairs({'xmake','cmake','xmake'}) do
            layout.preference = function() return backend end
            eq(layout.backend(root),backend)
            eq(layout.app_name(root),'Demo')
            eq(bm.detect_build_system(root),backend)
            local dir = backend=='cmake' and '/out/cmake/bin/Release/' or '/build/'
            eq(bm.find_project_executable('Release'),root .. dir .. exe)
        end
    end)
    layout.preference, bm._last_xmake = original, saved
    if not ok then error(err) end
end)

check('managed app and library targets retain their names and legacy modules still resolve', function()
    local layout = require('qt-assistant.core.project_layout')
    local manager = require('qt-assistant.core.project_manager')
    for _, backend in ipairs({'cmake','xmake'}) do
        local dir = vim.fs.normalize(temp_dir('app-' .. backend))
        local root = dir .. '/WindowDemo'
        require('qt-assistant.core.config').setup({project_root=root,build_system=backend})
        local opts = {build_system=backend,enable_tests=false}
        truthy(manager.new_project('WindowDemo','widget_app','17',dir,opts))
        eq(layout.app_name(root),'WindowDemo')
        eq(layout.project_root(root .. '/app'),root)
        eq(layout.target_dir(root,'WindowDemo'),root .. '/app')
        eq(layout.target_for_file(root,root .. '/app/ui/mainwindow.ui'),'WindowDemo')
        eq(layout.ui_dir(root),root .. '/app/ui')
        eq(vim.fn.filereadable(root .. '/app/src/main.cpp'),1)
        eq(vim.fn.isdirectory(root .. '/modules/WindowDemo'),0)
        local manifest = backend == 'cmake' and '/CMakeLists.txt' or '/xmake.lua'
        local text = table.concat(vim.fn.readfile(root .. manifest),'\n')
        truthy(text:find(backend=='cmake' and 'add_subdirectory(app)' or 'includes("app/xmake.lua")',1,true))
        truthy(manager.add_module('core','static_lib',root,opts))
        eq(layout.project_root(root .. '/modules/core'),root)
        eq(layout.target_dir(root,'core'),root .. '/modules/core')
        eq(#layout.modules(root),2)
        truthy(layout.link(root,'WindowDemo','core'))
        truthy(layout.add_dependency(root,'WindowDemo','fmt','fmt::fmt'))
        truthy(table.concat(vim.fn.readfile(root .. '/app' .. manifest),'\n'):find('fmt',1,true))
        local old = dir .. '/legacy'
        vim.fn.mkdir(old .. '/modules/OldApp','p')
        truthy(layout.initialize(old,'OldApp',backend,'17',false,false))
        write_file(old .. '/modules/OldApp' .. manifest, {' '})
        eq(layout.modules(old)[1],'OldApp')
        eq(layout.target_dir(old,'OldApp'),old .. '/modules/OldApp')
    end
end)

check('Qt output auto-hides only on success and remains available for review', function()
    local output = require('qt-assistant.core.run_output')
    local original, notify = vim.fn.jobstart, vim.notify
    local win = vim.api.nvim_get_current_win()
    local job
    vim.fn.jobstart = function(_, opts) job = opts; return 1 end
    vim.notify = function() end
    local ok, err = pcall(function()
        for _, code in ipairs({0,7}) do
            output.start({'sample.exe'}, vim.fn.getcwd(), false)
            eq(job.env.QT_FORCE_STDERR_LOGGING, '1')
            job.on_stderr(1, {'sample debug text', ''})
            job.on_stdout(1, {'sample stdout', ''})
            job.on_exit(1, code)
            vim.wait(80)
            eq(#vim.api.nvim_list_wins(), code == 0 and 1 or 2)
            output.show()
            local log = table.concat(vim.api.nvim_buf_get_lines(0,0,-1,false), ' ')
            truthy(log:find('sample debug text',1,true))
            truthy(log:find('sample stdout',1,true))
            vim.cmd('close')
            eq(vim.api.nvim_get_current_win(), win)
        end
    end)
    vim.fn.jobstart, vim.notify = original, notify
    if not ok then error(err) end
end)

check('Qt run controls wait for exit, preserve PID on cancel and stop only the owned job', function()
    local output = require('qt-assistant.core.run_output')
    local start, stop, pid = vim.fn.jobstart, vim.fn.jobstop, vim.fn.jobpid
    local notify, select_ui = vim.notify, vim.ui.select
    local jobs, stopped, choice = {}, {}, nil
    vim.fn.jobstart = function(_,opts) table.insert(jobs,opts); return #jobs end
    vim.fn.jobpid = function(id) return id + 1000 end
    vim.fn.jobstop = function(id) table.insert(stopped,id); return 1 end
    vim.notify = function() end
    vim.ui.select = function(items,_,cb) eq(#items,4); cb(items[choice]) end
    local function launch() output.start({'sample.exe'},vim.fn.getcwd(),false) end
    local function exit(id)
        jobs[id].on_exit(id,143)
        vim.wait(60)
    end
    local ok, err = pcall(function()
        launch()
        eq(output.status().job,1)
        eq(output.start({'sample.exe'},vim.fn.getcwd(),false),false)
        eq(#stopped,0)
        output.replace({'sample.exe'},vim.fn.getcwd(),false)
        eq(#jobs,1)
        eq(stopped[1],1)
        exit(1)
        eq(output.status().job,2)
        vim.cmd('QtRestart')
        eq(#jobs,2)
        exit(2)
        eq(output.status().job,3)
        vim.cmd('QtStop')
        eq(stopped[3],3)
        exit(3)
        eq(output.status().phase ~= 'running', true)
    end)
    vim.fn.jobstart, vim.fn.jobstop, vim.fn.jobpid = start, stop, pid
    vim.notify, vim.ui.select = notify, select_ui
    if not ok then error(err) end
end)

check('CMake publishes the selected VS configuration and refreshes native Ninja commands', function()
    local db = require('qt-assistant.core.cmake_database')
    local root = temp_dir('cmake database')
    local build = root .. '/build'
    db.prepare(build)
    local reply = build .. '/.cmake/api/v1/reply/'
    vim.fn.mkdir(reply, 'p')
    local function put(name, obj) write_file(reply .. name, {vim.json.encode(obj)}) end
    write_file(build .. '/CMakeCache.txt', {'CMAKE_GENERATOR:INTERNAL=Visual Studio 17 2022'})
    put('index-1.json', {reply={['client-qt-assistant']={['codemodel-v2']={jsonFile='model.json'}}}})
    put('model.json', {configurations={{name='Debug',targets={}}, {name='Release',targets={{jsonFile='app.json'}}}}})
    put('app.json', {paths={build='modules/demo'}, sources={{path='modules/demo/main.cpp'}},
        compileGroups={{language='CXX',sourceIndexes={0},defines={{define='NDEBUG'}},includes={{path='Qt Widgets'}}}}})
    db.publish(root,build,'Release')
    local file = root .. '/compile_commands.json'
    local command = vim.json.decode(vim.fn.readfile(file)[1])[1].command
    truthy(command:find('NDEBUG',1,true) and command:find('Qt Widgets',1,true))
    write_file(build .. '/CMakeCache.txt', {'CMAKE_GENERATOR:INTERNAL=Ninja'})
    local native = '[{"file":"main.cpp","command":"clang++ -c main.cpp","directory":"."}]'
    write_file(build .. '/compile_commands.json', {native})
    db.publish(root,build,'Debug')
    eq(vim.fn.readfile(file)[1],native)
end)

check('xmake build is dispatched through Qt build_project', function()
    local dir = temp_dir('xmake-build')
    write_file(dir .. '/xmake.lua', {
        'add_rules("mode.debug", "mode.release")',
        'target("demo")',
        '    add_rules("qt.console")',
    })
    require('qt-assistant.core.config').setup({
        project_root = dir,
        build_system = 'auto',
        enable_default_keymaps = false,
        vcpkg = { enabled = false },
    })

    local system = require('qt-assistant.core.system')
    local original_find = system.find_executable
    local original_jobstart = vim.fn.jobstart
    local export, completed, build
    system.find_executable = function(name)
        if name == 'xmake' or name == 'xmake.exe' then
            return '/usr/bin/xmake'
        end
        return original_find(name)
    end
    vim.fn.jobstart = function(cmd, opts)
        if cmd[2] == 'project' then
            export = { cmd = cmd, cwd = opts.cwd }
            write_file(dir .. '/compile_commands.json', { '[{"file":"main.cpp"}]' })
        end
        if cmd[2] == 'lua' and opts and opts.on_stdout then
            -- Mode query: the project already targets the selected mode.
            vim.schedule(function()
                opts.on_stdout(1, { 'QTMODE|debug', '' })
                if opts.on_exit then
                    opts.on_exit(1, 0)
                end
            end)
            return 1
        end
        if cmd[2] ~= 'f' then
            build = build or { cmd = cmd, cwd = opts and opts.cwd }
        end
        if opts and opts.on_exit then
            vim.schedule(function()
                opts.on_exit(1, 0)
            end)
        end
        return 1
    end

    local ok_call, err = pcall(function()
        require('qt-assistant.core.build_manager').build_project('Debug', { on_success = function() completed = true end })
        local finished = vim.wait(1000, function()
            return completed == true
        end)
        truthy(finished, 'xmake build did not start')
        eq(build.cmd[1], '/usr/bin/xmake')
        eq(table.concat(build.cmd, ' '), '/usr/bin/xmake -P ' .. dir .. ' -y')
        eq(build.cwd, dir)
        eq(export.cwd, dir)
        eq(table.concat(export.cmd, ' '), '/usr/bin/xmake project -k compile_commands --lsp=clangd')
    end)

    system.find_executable = original_find
    vim.fn.jobstart = original_jobstart
    if not ok_call then
        error(err)
    end
end)

check('xmake build reconfigures when the selected mode differs', function()
    local dir = temp_dir('xmake-mode')
    write_file(dir .. '/xmake.lua', {
        'add_rules("mode.debug", "mode.release")',
        'target("demo")',
        '    add_rules("qt.console")',
    })
    require('qt-assistant.core.config').setup({
        project_root = dir,
        build_system = 'auto',
        enable_default_keymaps = false,
        vcpkg = { enabled = false },
    })

    local system = require('qt-assistant.core.system')
    local original_find = system.find_executable
    local original_jobstart = vim.fn.jobstart
    local steps, build = {}, nil
    system.find_executable = function(name)
        if name == 'xmake' or name == 'xmake.exe' then
            return '/usr/bin/xmake'
        end
        return original_find(name)
    end
    vim.fn.jobstart = function(cmd, opts)
        if cmd[2] ~= 'lua' then
            table.insert(steps, table.concat(cmd, ' '))
        end
        if cmd[2] == 'lua' and opts and opts.on_stdout then
            -- Mode query: the project was last configured in release mode.
            vim.schedule(function()
                opts.on_stdout(1, { 'QTMODE|release', '' })
                if opts.on_exit then
                    opts.on_exit(1, 0)
                end
            end)
            return 1
        end
        if cmd[2] ~= 'f' then
            build = build or { cmd = cmd, cwd = opts and opts.cwd }
        end
        if opts and opts.on_exit then
            vim.schedule(function()
                opts.on_exit(1, 0)
            end)
        end
        return 1
    end

    local ok_call, err = pcall(function()
        require('qt-assistant.core.build_manager').build_project('Debug', {})
        truthy(vim.wait(1000, function()
            return build ~= nil
        end), 'xmake build did not start after reconfigure')
        eq(steps[1], '/usr/bin/xmake f -m debug -P ' .. dir .. ' -y')
        eq(build.cmd[1], '/usr/bin/xmake')
        eq(table.concat(build.cmd, ' '), '/usr/bin/xmake -P ' .. dir .. ' -y')
    end)

    system.find_executable = original_find
    vim.fn.jobstart = original_jobstart
    if not ok_call then
        error(err)
    end
end)

check('xmake executable lookup and project generation', function()
    local dir = temp_dir('xmake-gen')
    local project_root = dir .. '/generated'
    local os = require('qt-assistant.core.system').get_os()
    local os_dir = ({ windows = 'windows', macos = 'macosx', linux = 'linux' })[os] or 'linux'
    local suffix = os == 'windows' and '.exe' or ''
    local exe = project_root .. '/build/' .. os_dir .. (os == 'windows' and '/x64' or '/x86_64') .. '/debug/WidgetDemo' .. suffix
    write_file(exe, { '' })
    vim.fn.setfperm(exe, 'rwxr-xr-x')

    local project_manager = require('qt-assistant.core.project_manager')
    local content = project_manager.generate_xmake_content('widget_app', 'WidgetDemo', '17', {
        enable_tests = true,
        test_framework = 'qt',
    })
    truthy(content:find('qt%.widgetapp', 1), 'widget rule missing')
    truthy(content:find('c%+%+17', 1), 'c++ standard missing')
    truthy(content:find('WidgetDemo_tests', 1, true), 'test target missing')
    truthy(content:find('ui/%*%.ui', 1) or content:find('ui/*.ui', 1, true), 'ui files missing')

    truthy(content:find('add_files("include/*.h")', 1, true), 'moc headers missing')
    local created = project_manager.new_project('WidgetDemo', 'widget_app', '17', dir, {
        enable_tests = false,
        generate_xmake = true,
    })
    eq(created, true)
    local generated_root = dir .. '/WidgetDemo'
    eq(vim.fn.filereadable(generated_root .. '/CMakeLists.txt'), 1)
    eq(vim.fn.filereadable(generated_root .. '/xmake.lua'), 1)
    eq(vim.fn.filereadable(generated_root .. '/src/main.cpp'), 1)
    truthy(vim.fn.readfile(generated_root .. '/ui/mainwindow.ui')[1]:match('^<%?xml'), 'XML declaration must start at byte one')
    local generated = table.concat(vim.fn.readfile(generated_root .. '/xmake.lua'), '\n')
    truthy(generated:find('qt%.widgetapp', 1), 'generated xmake.lua is not a Qt widget app')

    require('qt-assistant.core.config').setup({
        project_root = project_root,
        build_system = 'xmake',
        enable_default_keymaps = false,
    })
    write_file(project_root .. '/xmake.lua', vim.split(content, '\n', { plain = true }))
    local found = require('qt-assistant.core.build_manager').find_project_executable('Debug')
    eq(found, exe)
end)

check('CMake resolves Debug postfix and Release in dual projects', function()
    local root = temp_dir('cmake-postfix')
    local name = vim.fn.fnamemodify(root, ':t')
    local suffix = vim.fn.has('win32') == 1 and '.exe' or ''
    local bm = require('qt-assistant.core.build_manager')
    write_file(root .. '/CMakeLists.txt', { 'project(' .. name .. ')' })
    write_file(root .. '/xmake.lua', { 'target("' .. name .. '")' })
    local debug_exe = root .. '/out/cmake/bin/Debug/' .. name .. 'd' .. suffix
    local release_exe = root .. '/out/cmake/bin/Release/' .. name .. suffix
    write_file(debug_exe, {})
    eq(bm.find_project_executable('Debug', root, 'cmake'), debug_exe)
    write_file(release_exe, {})
    eq(bm.find_project_executable('Debug', root, 'cmake'), debug_exe)
    eq(bm.find_project_executable('Release', root, 'cmake'), release_exe)
end)

check('build mode selection persists per project', function()
    local mode = require('qt-assistant.core.build_mode')
    local root = temp_dir('build-mode')
    write_file(root .. '/CMakeLists.txt', { 'project(' .. vim.fn.fnamemodify(root, ':t') .. ')' })
    eq(mode.get(root), mode.default)
    eq(mode.normalize(' release '), 'Release')
    eq(mode.normalize('debug'), 'Debug')
    eq(mode.normalize('nonsense'), nil)
    truthy(mode.set(root, 'release'), 'set should succeed')
    eq(mode.get(root), 'Release')
    eq(mode.xmake_mode(root), 'release')
    mode.set(root, 'RelWithDebInfo')
    eq(mode.xmake_mode(root), 'releasedbg')
    -- 状态栏：无 CMakeCache 时缺省 Qt 前缀；xmake-only 项目独立记忆
    eq(mode.statusline(root), 'Qt │ CMake │ RelWithDebInfo')
    -- Selection is per project AND per build system: another root still uses the default.
    local other = temp_dir('build-mode-other')
    write_file(other .. '/xmake.lua', { 'target("other")' })
    eq(mode.get(other), mode.default)
    eq(mode.statusline(other), 'Qt │ Xmake │ Debug')
    truthy(mode.statusline(temp_dir('build-mode-empty')) == '', 'no build system should yield an empty statusline')
end)

check('connections helpers: param naming, class signals, signal formatting', function()
    local conn = require('qt-assistant.core.connections')
    eq(conn.default_params('bool'), 'bool checked')
    eq(conn.default_params('int,int'), 'int value, int value2')
    eq(conn.default_params('QString'), 'QString text')
    eq(conn.default_params(''), '')
    local signals = conn.parse_class_signals(table.concat({
        'class FooWidget : public QWidget {',
        '    Q_OBJECT',
        'public:',
        '    explicit FooWidget(QWidget *parent = nullptr);',
        'signals:',
        '    void valueRequested(int value);',
        '    void refreshed();',
        'public slots:',
        '    void reload();',
        '};',
    }, '\n'), 'FooWidget')
    eq(table.concat(signals, '\n'), 'valueRequested(int value)\nrefreshed()')
    truthy(conn.format_signal('clicked(bool)'):find('单击', 1, true) ~= nil, 'desc expected for clicked')
    eq(conn.format_signal('weirdCustomSig(int)'), 'weirdCustomSig(int)')
end)

check('events manager collects connects, auto slots and disconnects', function()
    local em = require('qt-assistant.core.events_manager')
    local root = temp_dir('events-manager')
    local name = vim.fn.fnamemodify(root, ':t')
    write_file(root .. '/CMakeLists.txt', { 'project(' .. name .. ')' })
    local cpp = root .. '/src/mainwindow.cpp'
    write_file(cpp, {
        '#include "mainwindow.h"',
        '#include "ui_mainwindow.h"',
        'void MainWindow::setup() {',
        '    ui->setupUi(this);',
        '    connect(ui->saveButton, &QPushButton::clicked,',
        '            this, &MainWindow::onSaveClicked);',
        '    connect(ui->nameEdit, &QLineEdit::textChanged, this, [this](const QString &) {',
        '        // lambda',
        '    });',
        '    connect(ui->quitButton, &QPushButton::clicked, this, &MainWindow::onQuit);',
        '}',
        'void MainWindow::onSaveClicked(bool checked) {',
        '    (void)checked;',
        '}',
    })
    write_file(root .. '/src/mainwindow.h', {
        '#pragma once',
        'class MainWindow : public QMainWindow {',
        '    Q_OBJECT',
        'private slots:',
        '    void on_nameEdit_textChanged();',
        '    void onSaveClicked(bool checked);',
        '};',
    })

    local data = em.collect_current(cpp)
    truthy(data, 'collect_current should resolve the project sources')
    local connects, autos = {}, {}
    for _, entry in ipairs(data.entries) do
        if entry.kind == 'connect' then
            connects[#connects + 1] = entry
        else
            autos[#autos + 1] = entry
        end
    end
    eq(#connects, 3)
    eq(connects[1].signal, 'clicked')
    eq(connects[1].slot, 'onSaveClicked')
    eq(connects[1].exists, true)
    truthy(connects[2].lambda, 'lambda connection should be detected')
    eq(connects[2].exists, true)
    eq(connects[3].slot, 'onQuit')
    eq(connects[3].exists, false)
    eq(#autos, 1)
    eq(autos[1].slot, 'on_nameEdit_textChanged')
    eq(autos[1].exists, true)

    -- 缺失槽检查
    local missing = 0
    for _, entry in ipairs(data.entries) do
        if not entry.exists and not entry.lambda then
            missing = missing + 1
        end
    end
    eq(missing, 1)

    -- 解除第一条 connect（保留槽函数）：跨行语句应整段删除
    local buf = vim.fn.bufadd(cpp)
    vim.fn.bufload(buf)
    local before = vim.api.nvim_buf_line_count(buf)
    truthy(em.disconnect_entry(data.ctx, connects[1]), 'disconnect should remove the connect statement')
    local after = vim.api.nvim_buf_line_count(buf)
    eq(before - after, connects[1].end_row - connects[1].row + 1)
    local text = table.concat(vim.api.nvim_buf_get_lines(buf, 0, -1, false), '\n')
    truthy(text:find('void MainWindow::onSaveClicked(bool checked)', 1, true) ~= nil, 'slot implementation must survive')
    truthy(text:find('saveButton', 1, true) == nil, 'connect line must be gone')
end)

check('widgets: ui tree, xml/cpp generation and property parsing', function()
    local widgets = require('qt-assistant.core.widgets')
    local ui_xml = table.concat({
        '<ui version="4.0">',
        ' <widget class="QWidget" name="Form">',
        '  <layout class="QVBoxLayout" name="verticalLayout">',
        '   <item>',
        '    <widget class="QPushButton" name="okButton">',
        '     <property name="text">',
        '      <string>OK</string>',
        '     </property>',
        '    </widget>',
        '   </item>',
        '  </layout>',
        ' </widget>',
        '</ui>',
    }, '\n')
    local tree = widgets.collect_tree(ui_xml)
    eq(#tree, 3)
    eq(tree[1].kind, 'QWidget')
    eq(tree[1].path, 'Form')
    eq(tree[2].kind, 'QVBoxLayout')
    eq(tree[2].path, 'Form └ verticalLayout')
    eq(tree[3].kind, 'QPushButton')
    eq(tree[3].path, 'Form └ verticalLayout └ okButton')
    truthy(tree[2].end_line and tree[2].end_line > tree[2].start_line, 'layout close line recorded')

    -- .ui XML 生成（普通容器 vs 网格包装）
    local plain = widgets.test_build_ui('QPushButton', { name = 'saveButton', text = '保存', width = '100', height = '32' }, tree[2])
    eq(plain[1], '<item>')
    eq(plain[2], '<widget class="QPushButton" name="saveButton">')
    eq(plain[#plain], '</item>')
    local grid_parent = { element = 'layout', kind = 'QGridLayout' }
    local gridded = widgets.test_build_ui('QPushButton', { name = 'cellButton' }, grid_parent, 1, 2)
    eq(gridded[1], '<item row="1" column="2">')
    eq(gridded[#gridded], '</item>')
    truthy(table.concat(gridded, '\n'):find('<widget class="QPushButton" name="cellButton">', 1, true) ~= nil)

    -- C++ 生成
    local cpp_lines, var = widgets.test_build_cpp('QPushButton', { name = 'saveButton', text = '保存', width = '100', height = '32' }, 'ui->verticalLayout', 'QVBoxLayout')
    eq(var, 'saveButton')
    eq(cpp_lines[1], 'auto *saveButton = new QPushButton(this);')
    eq(cpp_lines[2], 'saveButton->setObjectName("saveButton");')
    truthy(cpp_lines[4]:find('setFixedSize(100, 32)', 1, true) ~= nil)
    eq(cpp_lines[#cpp_lines], 'ui->verticalLayout->addWidget(saveButton);')

    -- 属性解析
    local lines = vim.split(ui_xml, '\n', { plain = true })
    local props = widgets.test_parse_properties(lines, 5, 9)
    eq(props.text, 'OK')
end)

check('qmake artifact uses TARGET rather than the directory name', function()
    local root = temp_dir('qmake-target')
    local suffix = vim.fn.has('win32') == 1 and '.exe' or ''
    write_file(root .. '/project_file.pro', { 'TARGET = QtNamedTarget' })
    write_file(root .. '/build/QtNamedTarget' .. suffix, { '' })
    eq(require('qt-assistant.core.build_manager').find_project_executable('Debug',root,'qmake'),
        root .. '/build/QtNamedTarget' .. suffix)
end)

check('run gate rejects artifacts from another build mode', function()
    local bm = require('qt-assistant.core.build_manager')
    local root = temp_dir('mode-gate')
    local name = vim.fn.fnamemodify(root, ':t')
    local suffix = vim.fn.has('win32') == 1 and '.exe' or ''
    write_file(root .. '/CMakeLists.txt', { 'project(' .. name .. ')' })
    write_file(root .. '/build/CMakeCache.txt', { 'CMAKE_BUILD_TYPE:STRING=Debug' })
    local exe = root .. '/build/' .. name .. suffix
    write_file(exe, {})
    truthy(bm.artifact_matches_mode(exe, 'Debug', root, 'cmake'))
    truthy(not bm.artifact_matches_mode(exe, 'Release', root, 'cmake'))
    -- Per-config output directories override the cache record.
    local release_exe = root .. '/build/bin/Release/' .. name .. suffix
    write_file(release_exe, {})
    truthy(bm.artifact_matches_mode(release_exe, 'Release', root, 'cmake'))
    truthy(bm.artifact_matches_mode(root .. '/build/windows/x86_64/release/' .. name .. suffix,
        'Release', root, 'xmake'))
    truthy(bm.artifact_matches_mode(root .. '/build/windows/x86_64/minsizerel/' .. name .. suffix,
        'MinSizeRel', root, 'xmake'))
    truthy(not bm.artifact_matches_mode(root .. '/build/windows/x86_64/minsizerel/' .. name .. suffix,
        'Debug', root, 'xmake'))
    truthy(not bm.artifact_matches_mode(root .. '/build/windows/x86_64/debug/' .. name .. suffix,
        'Release', root, 'xmake'))
    truthy(bm.artifact_matches_mode(exe, 'Debug', root, 'qmake'))
end)

check('QtConnect discovers Designer and C++ senders and inserts once', function()
    local base = temp_dir('connect')
    local cpp = base .. '/panel.cpp'
    write_file(cpp, {
        'void Panel::init() {', '    ui->setupUi(this);',
        '    auto *edit = new QLineEdit(this);', '    // auto ignored = new QPushButton;', '}',
    })
    write_file(base .. '/panel.h', {
        'class Panel : public QWidget {', 'private slots:', 'void save();',
        'void check(bool checked);', 'void wrong(int value);', '};',
    })
    write_file(base .. '/panel.ui', {
        '<ui><widget class="QWidget" name="Panel"><widget name="button" class="QPushButton"/>',
        '<action name="actionSave"/></widget></ui>',
    })
    local original, notify = vim.ui.select, vim.notify
    local old = vim.api.nvim_get_current_buf()
    local buf = vim.fn.bufadd(cpp)
    vim.fn.bufload(buf)
    vim.api.nvim_set_current_buf(buf)
    local ok, err = pcall(function()
        local answer, warning, step
        vim.notify = function(msg) warning = msg end
        vim.ui.select = function(items, opts, cb)
            step = step + 1
            if step == 1 then
                eq(#items, 4)
                for _, item in ipairs(items) do
                    if item.expr == 'ui->button' then return cb(item) end
                end
                error('button missing')
            elseif step == 2 then
                eq(items[1].sig, 'clicked(bool)')
                truthy(items[1].l:find('clicked', 1, true) ~= nil)
                cb(items[1])
            elseif step == 3 then
                local existing = {}
                local lambdas = 0
                for _, option in ipairs(items) do
                    if option.k == 'lambda' then lambdas = lambdas + 1 end
                    if option.k == 'existing' then
                        existing[#existing + 1] = option.slot
                    end
                end
                eq(lambdas, 1)
                truthy(vim.tbl_contains(existing, 'check'))
                truthy(not vim.tbl_contains(existing, 'wrong'))
                for _, option in ipairs(items) do
                    if option.k == 'existing' and option.slot == 'save' then return cb(option) end
                end
                error('save option missing')
            else
                truthy(not opts.prompt:find('\n', 1, true))
                truthy(opts.prompt:find('clicked', 1, true))
                cb(answer and items[1] or nil)
            end
        end
        step = 0
        vim.cmd('QtConnect')
        eq(vim.api.nvim_buf_line_count(buf), 5)
        answer, step = true, 0
        vim.cmd('QtConnect')
        eq(vim.api.nvim_buf_get_lines(buf, 2, 3, false)[1],
            '    connect(ui->button, &QPushButton::clicked, this, &Panel::save);')
        step = 0
        vim.cmd('QtConnect')
        eq(vim.api.nvim_buf_line_count(buf), 6)
        truthy(warning and warning:find('QtConnect',1,true))
    end)
    vim.ui.select, vim.notify = original, notify
    vim.api.nvim_set_current_buf(old)
    vim.api.nvim_buf_delete(buf, {force=true})
    if not ok then error(err) end
end)

check('QtConnect guided input creates or reuses a named slot only after confirmation', function()
    local dir = temp_dir('guided-connect')
    local cpp, h = dir .. '/panel.cpp', dir .. '/panel.h'
    write_file(cpp, {'void Panel::init() {', '    auto *saveButton = new QPushButton(this);', '}'})
    write_file(h, {'class Panel : public QWidget {', '    Q_OBJECT', 'public:', '    void save();', '    void wrong(int);', '};'})
    local old, select, input, notify = vim.api.nvim_get_current_buf(), vim.ui.select, vim.ui.input, vim.notify
    local b, head = vim.fn.bufadd(cpp), vim.fn.bufadd(h)
    vim.fn.bufload(b)
    vim.fn.bufload(head)
    vim.api.nvim_set_current_buf(b)
    local ok, err = pcall(function()
        local name, cancel, message = 'handleSave', true, nil
        vim.notify = function(msg) message=msg end
        vim.ui.select = function(items, opts, cb)
            if cancel and opts.prompt:match('^4/4') then return cb(nil) end
            cb(items[1])
        end
        vim.ui.input = function(opts,cb)
            if opts.prompt:match('^1/4') then return cb('saveButton') end
            eq(opts.default,'onSaveButtonClicked')
            cb(name)
        end
        vim.cmd('QtConnect')
        truthy(not vim.bo[b].modified and not vim.bo[head].modified)
        cancel, name = false, 'wrong'
        vim.cmd('QtConnect saveButton')
        truthy(message and not vim.bo[b].modified and not vim.bo[head].modified)
        name = 'save()'
        vim.cmd('QtConnect saveButton')
        truthy(not vim.bo[head].modified)
        name = 'handleSave'
        vim.cmd('QtConnect')
        local src = table.concat(vim.api.nvim_buf_get_lines(b,0,-1,false),'\n')
        local header = table.concat(vim.api.nvim_buf_get_lines(head,0,-1,false),'\n')
        truthy(src:find('&Panel::save);',1,true))
        truthy(src:find('&Panel::handleSave);',1,true))
        truthy(src:find('void Panel::handleSave(bool checked)',1,true))
        truthy(header:find('private slots:\n    void handleSave(bool checked);',1,true))
        eq(#vim.fn.readfile(cpp),3)
        eq(#vim.fn.readfile(h),6)
    end)
    vim.ui.select, vim.ui.input, vim.notify = select, input, notify
    vim.api.nvim_set_current_buf(old)
    for _, buf in ipairs({b,head}) do vim.api.nvim_buf_delete(buf, {force=true}) end
    if not ok then error(err) end
end)

check('scripts module serves builtins and file overrides', function()
    local dir = temp_dir('scripts')
    require('qt-assistant.core.config').setup({
        project_root = dir,
        enable_default_keymaps = false,
        vcpkg = { enabled = false },
    })
    local scripts = require('qt-assistant.core.scripts')
    local available = scripts.get_available_scripts()
    eq(#available, 5)
    eq(available[1].name, 'build')
    eq(scripts.init_scripts_directory(), true)
    eq(vim.fn.filereadable(dir .. '/scripts/README.md'), 1)
    write_file(dir .. '/scripts/build.sh', { '#!/bin/sh', '# custom build', 'echo build' })
    local overridden = false
    local builtin_hidden = true
    for _, script in ipairs(scripts.get_available_scripts()) do
        if script.name == 'build' and script.builtin then
            builtin_hidden = false
        elseif script.name == 'build' and script.path then
            overridden = true
            eq(script.description, 'custom build')
        end
    end
    eq(overridden, true)
    eq(builtin_hidden, true)
    eq(scripts.edit_script('clean'), false)
end)

check('keymap callbacks can run', function()
    local dir = temp_dir('keymaps')
    write_file(dir .. '/sample.ui', {
        '<?xml version="1.0" encoding="UTF-8"?>',
        '<ui version="4.0"><class>Sample</class>',
        '<widget class="QWidget" name="Sample"/>',
        '</ui>',
    })
    vim.cmd('cd ' .. vim.fn.fnameescape(dir))
    local qa = require('qt-assistant')
    qa.setup({
        project_root = dir,
        enable_default_keymaps = true,
        keymaps = { preset = 'full' },
        vcpkg = { enabled = false },
        export = { enabled = false },
    })

    local original_input = vim.fn.input
    local original_inputlist = vim.fn.inputlist
    local original_ui_input = vim.ui.input
    local original_ui_select = vim.ui.select
    -- Keymap checks must not launch Designer or real builds.
    local original_jobstart = vim.fn.jobstart
    vim.fn.jobstart = function() return 1 end
    local original_notify = vim.notify
    local original_open = install_window_fallback()
    vim.fn.input = function()
        return ''
    end
    vim.fn.inputlist = function()
        return 0
    end
    vim.ui.input = function(_, cb)
        if cb then
            cb(nil)
        end
    end
    vim.ui.select = function(_, _, cb)
        if cb then
            cb(nil)
        end
    end

    local ok_call, err = pcall(function()
        local function invoke(mode, bufnr)
            local maps = vim.api.nvim_get_keymap(mode)
            if bufnr then
                maps = vim.api.nvim_buf_get_keymap(bufnr, mode)
            end
            for _, map in ipairs(maps) do
                local lhs = map.lhs or ''
                local mine = lhs:find('q', 1, true) or lhs:find('gd', 1, true) or lhs:find('gc', 1, true) or lhs:find('gu', 1, true)
                if mine and map.callback then
                    local ran, callback_err = pcall(map.callback)
                    if not ran then
                        error('keymap ' .. lhs .. ' failed: ' .. tostring(callback_err))
                    end
                end
            end
        end
        invoke('n')
        vim.cmd('edit ' .. vim.fn.fnameescape(dir .. '/sample.ui'))
        invoke('n', vim.api.nvim_get_current_buf())
        vim.cmd('enew')
        local cpp = dir .. '/sample.cpp'
        write_file(cpp, { 'int main(){return 0;}' })
        vim.cmd('edit ' .. vim.fn.fnameescape(cpp))
        invoke('n', vim.api.nvim_get_current_buf())
        local ui = require('qt-assistant.ui')
        ui.show_class_creator()
        ui.show_script_manager()
        ui.show_project_manager()
        ui.show_designer_manager()
        ui.show_build_manager()
    end)

    vim.wait(50)
    vim.fn.jobstart = original_jobstart
    vim.notify = original_notify
    vim.api.nvim_open_win = original_open
    vim.fn.input = original_input
    vim.fn.inputlist = original_inputlist
    vim.ui.input = original_ui_input
    vim.ui.select = original_ui_select
    vim.cmd('cd ' .. vim.fn.fnameescape(root))
    if not ok_call then
        error(err)
    end
end)

check('every user command loads without error', function()
    local dir = temp_dir('commands')
    write_file(dir .. '/CMakeLists.txt', {
        'cmake_minimum_required(VERSION 3.16)',
        'project(Smoke LANGUAGES CXX)',
    })
    vim.cmd('cd ' .. vim.fn.fnameescape(dir))
    require('qt-assistant.core.config').setup({
        project_root = dir,
        enable_default_keymaps = false,
        vcpkg = { enabled = false },
        export = { enabled = false },
        third_party = { enabled = false },
    })

    local original_input = vim.fn.input
    local original_inputlist = vim.fn.inputlist
    local original_ui_input = vim.ui.input
    local original_ui_select = vim.ui.select
    local original_notify = vim.notify
    local original_jobstart = vim.fn.jobstart
    local original_open = install_window_fallback()
    vim.notify = function(msg, level)
        io.stdout:write(string.format('notify %s: %s\n', tostring(level), tostring(msg):gsub('\n', ' | ')))
    end
    vim.fn.input = function()
        return ''
    end
    vim.fn.inputlist = function()
        return 0
    end
    vim.ui.input = function(_, cb)
        if cb then
            cb(nil)
        end
    end
    vim.ui.select = function(_, _, cb)
        if cb then
            cb(nil)
        end
    end
    vim.fn.jobstart = function(_, opts)
        if opts and opts.on_exit then
            vim.schedule(function()
                opts.on_exit(1, 0)
            end)
        end
        return 1
    end
    -- :QtDocs 的离线搜索是异步的：结果可能在桩恢复后才回调并弹出选择器，直接短路
    local docset = require('qt-assistant.core.docset')
    local original_docset_show = docset.show
    docset.show = function() end
    vim.api.nvim_open_win = function(buf, enter, config)
        config = vim.tbl_extend('force', {}, config or {})
        local max_h = math.max(1, (vim.o.lines or 24) - 2)
        local max_w = math.max(1, (vim.o.columns or 80) - 2)
        if not config.height or config.height > max_h then
            config.height = math.min(max_h, config.height or max_h)
        end
        if not config.width or config.width > max_w then
            config.width = math.min(max_w, config.width or max_w)
        end
        if config.height < 1 then
            config.height = 1
        end
        if config.width < 1 then
            config.width = 1
        end
        config.row = math.max(0, config.row or 0)
        config.col = math.max(0, config.col or 0)
        local ok, win_or_err = pcall(original_open, buf, enter, config)
        if ok then
            return win_or_err
        end
        return vim.api.nvim_get_current_win()
    end

    local ok_call, err = pcall(function()
        local commands = {}
        for name in pairs(COMMAND_TARGETS) do
            table.insert(commands, name)
        end
        table.sort(commands)
        for _, name in ipairs(commands) do
            local ran, cmd_err = pcall(vim.cmd, name)
            if not ran then
                error(name .. ' failed: ' .. tostring(cmd_err))
            end
            if vim.bo.filetype == 'qt_assistant_prompt' then vim.cmd('normal q') end
            if vim.b.qt_guide or vim.bo.filetype == 'qt_assistant_settings' then
                vim.cmd('normal q')
            end
        end
        vim.wait(200)
    end)

    vim.notify = original_notify
    vim.fn.input = original_input
    vim.fn.inputlist = original_inputlist
    vim.ui.input = original_ui_input
    vim.ui.select = original_ui_select
    vim.fn.jobstart = original_jobstart
    vim.api.nvim_open_win = original_open
    docset.show = original_docset_show
    vim.cmd('cd ' .. vim.fn.fnameescape(root))
    if not ok_call then
        error(err)
    end
end)

check('async project search is bounded, ignores build folders, and can be cancelled', function()
    local project_manager = require('qt-assistant.core.project_manager')
    local base = temp_dir('async-project-search')
    write_file(base .. '/App/CMakeLists.txt', { 'project(App)' })
    write_file(base .. '/Nested/Tool/xmake.lua', { 'target("Tool")' })
    write_file(base .. '/Ignored/build/generated.pro', { 'TARGET = generated' })
    write_file(base .. '/Ignored/node_modules/vendor.pro', { 'TARGET = vendor' })
    local projects, stats
    project_manager.discover_projects_async({
        paths = { base }, depth = 3, limit = 20, refresh = true,
    }, function(found, info)
        projects, stats = found, info
    end)
    truthy(vim.wait(4000, function() return projects ~= nil end, 10),
        'asynchronous project scan did not complete')
    local joined = table.concat(projects, '\n')
    truthy(joined:find('/App', 1, true) ~= nil, 'CMake project not discovered')
    truthy(joined:find('/Nested/Tool', 1, true) ~= nil, 'nested xmake project not discovered')
    truthy(not joined:find('/build', 1, true), 'build directory should be ignored')
    truthy(not joined:find('/node_modules', 1, true), 'node_modules should be ignored')
    truthy(stats.directories <= 1200, 'directory budget exceeded')

    local invoked = false
    local cancel = project_manager.discover_projects_async({
        paths = { base }, refresh = true,
    }, function() invoked = true end)
    cancel()
    vim.wait(100)
    eq(invoked, false, 'cancelled scan should not invoke callback')
end)

check('project picker opens without synchronous discovery', function()
    local project_manager = require('qt-assistant.core.project_manager')
    local qt_assistant = require('qt-assistant')
    local original_discover = project_manager.discover_projects
    local original_select = vim.ui.select
    local picker_items
    project_manager.discover_projects = function()
        error('blocking discovery is forbidden in the interactive picker')
    end
    vim.ui.select = function(items, _opts, _callback)
        picker_items = items
    end
    local ok, err = pcall(qt_assistant.open_project_interactive)
    project_manager.discover_projects = original_discover
    vim.ui.select = original_select
    if not ok then error(err) end
    truthy(picker_items and #picker_items >= 2, 'picker was not opened immediately')
    eq(picker_items[#picker_items - 1].action, 'search')
    eq(picker_items[#picker_items].action, 'browse')
end)

check('UI picker scans asynchronously and ignores generated files', function()
    local designer = require('qt-assistant.core.designer')
    local base = temp_dir('async-ui-search')
    write_file(base .. '/ui/controls/main.ui', {
        '<?xml version="1.0"?><ui><class>MainView</class></ui>',
    })
    write_file(base .. '/build/generated.ui', {
        '<?xml version="1.0"?><ui><class>Generated</class></ui>',
    })
    local files
    designer.find_ui_files_async(base, function(found)
        files = found
    end, { refresh = true })
    truthy(vim.wait(4000, function() return files ~= nil end, 10),
        'async UI file search did not complete')
    eq(#files, 1, 'unexpected UI files discovered')
    eq(files[1].class_name, 'MainView')
    truthy(files[1].relative_path:find('controls/main.ui', 1, true) ~= nil)

    local cached = designer.find_ui_files(base)
    eq(#cached, 1, 'synchronous compatibility lookup should use cached results')
end)

check('custom Qt keymap prefix avoids LazyVim quit/session bindings', function()
    local config = require('qt-assistant.core.config')
    local qa = require('qt-assistant')
    local old_set = vim.keymap.set
    local captured = {}
    vim.keymap.set = function(mode, lhs, rhs, opts)
        captured[lhs] = { mode = mode, rhs = rhs, opts = opts }
    end
    local ok, err = pcall(function()
        config.setup({ keymaps = { prefix = '<leader>Q', preset = 'minimal' },
            enable_default_keymaps = false })
        qa.setup_keymaps()
    end)
    vim.keymap.set = old_set
    if not ok then error(err) end
    truthy(captured['<leader>Qa'], 'Qt menu should use the chosen prefix')
    truthy(captured['<leader>Qd'], 'Qt Designer should use the chosen prefix')
    truthy(captured['<leader>Qo'], 'Qt project picker should use the chosen prefix')
    eq(captured['<leader>qd'], nil, 'must not shadow LazyVim session shortcut')
    eq(captured['<leader>qq'], nil, 'must not shadow LazyVim Quit All')
end)

check('QtHelp discovers only real host Qt shortcuts', function()
    local qt = require('qt-assistant')
    local cfg = require('qt-assistant.core.config')
    local old_g, old_b = vim.api.nvim_get_keymap, vim.api.nvim_buf_get_keymap
    vim.api.nvim_get_keymap = function()
        return {
            { lhs = ' Qa', rhs = '<cmd>QtAssistant<cr>', desc = 'Qt 助手' },
            { lhs = ' Qh', rhs = '<cmd>QtDocs<cr>', desc = 'Qt 离线文档' },
            { lhs = ' QH', rhs = '<cmd>QtHelp<cr>', desc = 'Qt 命令速查' },
            { lhs = ' qq', rhs = '<cmd>qa<cr>', desc = 'Quit All' },
        }
    end
    vim.api.nvim_buf_get_keymap = function()
        return { { lhs = ' gd', rhs = '', desc = 'Qt: 在 Designer 打开' } }
    end
    local ok, err = pcall(function()
        cfg.setup({ enable_default_keymaps = false,
            keymaps = { prefix = '<leader>Q', preset = 'minimal' } })
        local mappings = qt.get_help_keymaps()
        eq(#mappings, 4)
        local actual = {}
        for _, m in ipairs(mappings) do actual[m.key] = m.desc end
        eq(actual['<leader>Qa'], 'Qt 助手')
        eq(actual['<leader>Qh'], 'Qt 离线文档')
        eq(actual['<leader>QH'], 'Qt 命令速查')
        eq(actual['<leader>gd'], 'Qt: 在 Designer 打开')
        eq(actual['<leader>qq'], nil)
        eq(actual['<leader>qp'], nil)
    end)
    vim.api.nvim_get_keymap = old_g
    vim.api.nvim_buf_get_keymap = old_b
    if not ok then error(err) end
end)

check('docset renders fragment paths, extracts anchor symbols, and supports online fallback', function()
    local docset = require('qt-assistant.core.docset')
    local cfg = require('qt-assistant.core.config')

    eq(docset._extract_anchor_symbol({
        name = 'QAtomicInteger::testAndSetAcquire',
        path = 'doc.qt.io/qt-6/qatomicinteger.html#//apple_ref/Function/testAndSetAcquire',
    }), 'testAndSetAcquire')
    eq(docset._extract_anchor_symbol({
        name = 'QString::arg',
        path = 'doc.qt.io/qt-6/qstring.html',
    }), 'arg')
    eq(docset._find_symbol_line({
        '# QAtomicInteger',
        'Overview text',
        '### bool testAndSetAcquire(T expectedValue, T newValue)',
    }, 'testAndSetAcquire'), 3)

    local ds = temp_dir('docset-test') .. '/Qt.docset'
    write_file(ds .. '/Contents/Resources/docSet.dsidx', { '' })
    write_file(ds .. '/Contents/Resources/Documents/doc.qt.io/qt-6/qatomicinteger.html', {
        '<html><body><h1>QAtomicInteger</h1><h3>bool testAndSetAcquire()</h3><p>Atomic compare.</p></body></html>',
    })
    local python = vim.fn.executable('python3') == 1 and 'python3' or 'python'
    if vim.fn.executable(python) == 1 then
        local script = root .. '/scripts/docset.py'
        local res = vim.system({
            python, script, 'render', ds,
            'doc.qt.io/qt-6/qatomicinteger.html#//apple_ref/Function/testAndSetAcquire',
        }, { text = true }):wait(5000)
        eq(res.code, 0, 'fragment path render failed: ' .. tostring(res.stderr))
        truthy(res.stdout:find('testAndSetAcquire', 1, true) ~= nil, 'rendered markdown missing symbol')

        local dash_res = vim.system({
            python, script, 'render', ds,
            '<dash_entry_name=testAndSetAcquire>doc.qt.io/qt-6/qatomicinteger.html#//apple_ref/Function/testAndSetAcquire',
        }, { text = true }):wait(5000)
        eq(dash_res.code, 0, 'dash_entry prefix render failed: ' .. tostring(dash_res.stderr))

        local trav = vim.system({
            python, script, 'render', ds, '../../etc/passwd',
        }, { text = true }):wait(5000)
        truthy(trav.code ~= 0, 'path traversal must fail')
    end

    local old_system = vim.system
    local old_install = docset.install_docset
    local old_notify = vim.notify
    local captured_argv = nil
    local install_called = 0
    vim.notify = function() end
    vim.system = function(argv, _opts, cb)
        captured_argv = argv
        if cb then
            cb({ code = 1, stdout = '', stderr = 'mocked' })
        end
    end
    local ok, err = pcall(function()
        docset._docset = nil
        cfg.setup({
            enable_default_keymaps = false,
            docs = { docset_path = ds, auto_bootstrap = true },
        })
        docset.open_page({
            name = 'QAtomicInteger::testAndSetAcquire',
            path = 'doc.qt.io/qt-6/qatomicinteger.html#//apple_ref/Function/testAndSetAcquire',
        })
        truthy(captured_argv ~= nil, 'open_page did not invoke docset.py')
        eq(captured_argv[#captured_argv], '--fetch-online', 'online mode should pass --fetch-online')

        captured_argv = nil
        docset._docset = nil
        cfg.setup({
            enable_default_keymaps = false,
            docs = { docset_path = ds, auto_bootstrap = false },
        })
        docset.open_page({
            name = 'QAtomicInteger::testAndSetAcquire',
            path = 'doc.qt.io/qt-6/qatomicinteger.html#//apple_ref/Function/testAndSetAcquire',
        })
        truthy(captured_argv ~= nil, 'offline open_page did not invoke docset.py')
        truthy(captured_argv[#captured_argv] ~= '--fetch-online', 'offline mode must not pass --fetch-online')

        local missing_ds = temp_dir('docset-missing') .. '/Qt.docset'
        docset._docset = nil
        docset.install_docset = function(cb)
            install_called = install_called + 1
            if cb then cb(false) end
        end
        cfg.setup({
            enable_default_keymaps = false,
            docs = { docset_path = missing_ds, auto_bootstrap = true },
        })
        local search_done = false
        docset.search('QString', function() search_done = true end)
        eq(install_called, 1, 'online search should auto-download missing docset')
        eq(search_done, true)

        docset._docset = nil
        cfg.setup({
            enable_default_keymaps = false,
            docs = { docset_path = missing_ds, auto_bootstrap = false },
        })
        docset.search('QString', function() end)
        eq(install_called, 1, 'offline search must not auto-download missing docset')
    end)
    vim.system = old_system
    docset.install_docset = old_install
    vim.notify = old_notify
    docset._docset = nil
    if not ok then error(err) end
end)

check('QtDocs keeps the exact member, grouped rows and local page URL in the reading window', function()
    local python = vim.fn.exepath('python')
    if python == '' then python = vim.fn.exepath('python3') end
    if python == '' then return end
    local root_dir = temp_dir('qt-doc-reader') .. '/Qt.docset'
    write_file(root_dir .. '/Contents/Resources/docSet.dsidx', { '' })
    local rel = 'doc.qt.io/qt-6/qstring.html'
    write_file(root_dir .. '/Contents/Resources/Documents/' .. rel, {
        '<h1>QString</h1><h3 id="type">QString::size_type</h3>',
        '<a name="//apple_ref/Function/size"></a><h3>qsizetype QString::size()</h3>',
        '<p>查看 <a href="#type">type</a> and <a href="qchar.html#code">QChar</a></p>',
        '<table><tr><th colspan="2">Functions</th></tr><tr><td>Events</td><td>exec()</td></tr></table>',
    })
    write_file(root_dir .. '/Contents/Resources/Documents/doc.qt.io/qt-6/qchar.html', {
        '<h1>QChar</h1><h2 id="code">Code point</h2>',
    })
    local docs = require('qt-assistant.core.docset')
    local config = require('qt-assistant.core.config')
    local saved, open = config.get(), vim.ui.open
    local original = vim.api.nvim_get_current_win()
    local url
    vim.ui.open = function(path) url = path end
    docs._docset, docs._python = nil, nil
    config.setup({ docs = { docset_path = root_dir, auto_bootstrap = false, python = python } })
    local ok, err = pcall(function()
        docs.open_page({ name = 'QString::size', path = rel .. '#//apple_ref/Function/size' })
        truthy(vim.wait(5000, function() return vim.api.nvim_buf_get_name(0) == 'qt-docs://QString::size' end))
        eq(vim.fn.getline('.'), '### qsizetype QString::size()')
        truthy(vim.wo.wrap and not vim.wo.foldenable and vim.wo.conceallevel == 0)
        truthy(table.concat(vim.api.nvim_buf_get_lines(0, 0, -1, false), '\n'):find('exec()', 1, true))
        vim.api.nvim_feedkeys('gx', 'mx', false)
        truthy(url and url:match('^file:') and url:find('qstring.html#//apple_ref/Function/size', 1, true))
        local reader = vim.api.nvim_get_current_win()
        local function key(k)
            vim.api.nvim_feedkeys(vim.api.nvim_replace_termcodes(k, true, false, true), 'mx', false)
        end
        key(']l')
        eq(vim.fn.expand('<cword>'), 'type')
        key('<CR>')
        eq(vim.fn.getline('.'), '### QString::size_type')
        key('gx')
        truthy(url:find('qstring.html#type', 1, true))
        key('<C-o>')
        eq(vim.fn.expand('<cword>'), 'type')
        key(']l')
        eq(vim.fn.expand('<cword>'), 'QChar')
        key('<CR>')
        truthy(vim.wait(3000, function() return vim.fn.getline('.') == '## Code point' end))
        eq(vim.api.nvim_get_current_win(), reader)
        key('<C-o>')
        eq(vim.fn.expand('<cword>'), 'QChar', 'back should not relaunch the renderer')
        key('<C-i>')
        eq(vim.fn.getline('.'), '## Code point', 'forward should reuse the previous page')
        vim.api.nvim_feedkeys('q', 'mx', false)
        eq(vim.api.nvim_get_current_win(), original)
    end)
    vim.ui.open = open
    docs._docset, docs._python = nil, nil
    config.setup(saved)
    if not ok then error(err) end
end)

check('QtWidgets reads layout positions and plans insertions', function()
    dofile(root .. '/tests/widget_layout.lua')
end)

check('QtWidgetProperties reads and writes typed form and C++ properties', function()
    dofile(root .. '/tests/widget_properties.lua')
end)

check('QtWidgets compact overview and main window insertion targets', function()
    dofile(root .. '/tests/widget_overview.lua')
end)

check('Offline reference, K lookup and copy', function()
    dofile(root .. '/tests/reference.lua')
end)

check('Settings pages, guide, profile persistence and builds', function()
    dofile(root .. '/tests/settings.lua')
end)

check('QtDocs section navigation and image preview lifecycle', function()
    dofile(root .. '/tests/doc_reader.lua')
end)

io.stdout:write(string.format('\n%d passed, %d failed\n', passed, #failures))
io.stdout:flush()
if #failures > 0 then
    vim.cmd('cquit 1')
else
    vim.cmd('qa!')
end
