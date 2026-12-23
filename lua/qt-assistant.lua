-- Neovim Qt Assistant Plugin - Core Module
-- Qt项目辅助插件主模块

local M = {}

-- Configuration
M._config = nil

-- Initialize plugin
function M.setup(user_config)
	-- Use the dedicated config module for centralized configuration
	local config = require('qt-assistant.core.config')
	M._config = config.setup(user_config or {})

	local function detect_project_root(buf)
		if vim.bo[buf].buftype ~= "" or vim.api.nvim_buf_get_name(buf) == "" then
			return
		end
		local root = vim.fs.root(buf, function(name)
			return name == "xmake.lua" or name == "CMakeLists.txt" or name:match("%.pro$")
		end)
		if root then
			config.update_project_root(require("qt-assistant.core.project_layout").project_root(root))
		end
	end

	vim.api.nvim_create_autocmd({ "BufEnter", "BufFilePost" }, {
		group = vim.api.nvim_create_augroup("QtAssistantProjectRoot", { clear = true }),
		callback = function(event)
			detect_project_root(event.buf)
		end,
	})
	detect_project_root(vim.api.nvim_get_current_buf())
	require("qt-assistant.core.auto_include").setup()

	-- Setup keymaps if enabled
	if M._config.enable_default_keymaps then
		M.setup_keymaps()
	end
	
	-- Initialize debug integration (lazy)
	vim.schedule(function()
		local debug_ok, debug = pcall(require, 'qt-assistant.core.debug')
		if debug_ok then
			debug.init()
		end
	end)

	-- 离线文档 bootstrap: 首次使用自动装齐 docset/outline/解析器 (异步, 不阻塞)
	vim.schedule(function()
		pcall(function()
			require('qt-assistant.core.docset').bootstrap()
		end)
	end)

end

-- Get configuration
function M.get_config()
	if not M._config then
		local config = require('qt-assistant.core.config')
		M._config = config.get()
	end
	return M._config
end

-- Setup optimized keymaps for quick development
function M.setup_keymaps()
	local map = vim.keymap.set
	local config = require('qt-assistant.core.config').get()
	local preset = (config.keymaps and config.keymaps.preset) or 'minimal'
	preset = tostring(preset):lower()
    -- LazyVim reserves <leader>q for quit and session controls.
    local prefix = (config.keymaps and config.keymaps.prefix) or '<leader>q'

	map("n", prefix .. "ta", "<cmd>QtAddThirdParty<cr>", { desc = "Qt 添加第三方库" })
	map("n", prefix .. "tl", "<cmd>QtThirdPartyList<cr>", { desc = "Qt 查看第三方库" })
	map("n", prefix .. "tr", "<cmd>QtRemoveThirdParty<cr>", { desc = "Qt 移除第三方库配置" })
	map("n", prefix .. "ts", "<cmd>QtThirdPartySync<cr>", { desc = "Qt 同步第三方库配置" })
	map("n", prefix .. "td", "<cmd>QtThirdPartyDoctor<cr>", { desc = "Qt 检查第三方库" })

	-- Core Qt commands (essential workflow)
	map("n", prefix .. "a", function() M.show_main_interface() end, { desc = "Qt Assistant" })
	map("n", prefix .. "h", function() require('qt-assistant.core.docset').show() end, { desc = "Qt Docs (offline, <cword>)" })
	
	-- Project management (quick access)
	map("n", prefix .. "p", function() M.new_project_interactive() end, { desc = "New Qt Project (Interactive)" })
	if preset == 'full' then
		map("n", prefix .. "P", function() M.new_project_quick() end, { desc = "New Qt Project (Quick C++17)" })
	end
	map("n", prefix .. "o", function() M.open_project_interactive() end, { desc = "Open Qt Project" })
	
	-- UI Designer (rapid UI development)
	map("n", prefix .. "d", function() M.open_designer() end, { desc = "Qt Designer" })
	map("n", prefix .. "s", function() require("qt-assistant.core.connections").pick() end, { desc = "Qt 信号槽绑定" })
	map("n", prefix .. "u", function() M.create_new_ui_interactive() end, { desc = "New UI File" })
	map("n", prefix .. "e", function()
		require("qt-assistant.core.designer").select_ui_file_to_open()
	end, { desc = "Select UI File" })
	
	-- Class creation (smart class generation)
	map("n", prefix .. "c", function() M.create_class_interactive() end, { desc = "Create Qt Class" })
	map("n", prefix .. "f", function() M.create_class_from_current_ui() end, { desc = "Create Class from Current UI" })
	
	-- Build system (fast build & run)
	map("n", prefix .. "b", function() M.build_project() end, { desc = "Build Project" })
	map("n", prefix .. "bd", "<cmd>QtBuild Debug<cr>", { desc = "Qt Debug 构建" })
	map("n", prefix .. "br", "<cmd>QtBuild Release<cr>", { desc = "Qt Release 构建" })
	map("n", prefix .. "m", "<cmd>QtSelectBuildMode<cr>", { desc = "Qt 选择构建模式" })
	map("n", prefix .. "S", function() M.show_events() end, { desc = "Qt 事件管理器" })
	map("n", prefix .. "j", function() M.jump_to_slot() end, { desc = "Qt 跳转槽函数" })
	map("n", prefix .. "J", function() M.locate_control() end, { desc = "Qt 反向定位控件" })
	map("n", prefix .. "i", function() M.insert_widget() end, { desc = "Qt 插入控件" })
	map("n", prefix .. "I", function() M.show_widgets() end, { desc = "Qt 控件管理器" })
	map("n", prefix .. "v", function() M.widget_properties() end, { desc = "Qt 控件属性编辑" })
	map("n", prefix .. "l", function() require("qt-assistant.core.run_output").show() end, { desc = "Qt 运行输出" })
	map("n", prefix .. "r", function() M.run_project() end, { desc = "Run Project" })
	if preset == 'full' then
		-- Quick build+run is convenient but <leader>qq is commonly mapped to quit; avoid conflicts.
		map("n", prefix .. "A", function() M.quick_build_and_run() end, { desc = "Quick Build & Run" })
	end
	
	-- C++ Standard specific builds (Windows)
	if preset == 'full' then
		map("n", prefix .. "b1", function() M.build_with_std("11") end, { desc = "Build with C++11" })
		map("n", prefix .. "b4", function() M.build_with_std("14") end, { desc = "Build with C++14" })
		map("n", prefix .. "b7", function() M.build_with_std("17") end, { desc = "Build with C++17" })
		map("n", prefix .. "b20", function() M.build_with_std("20") end, { desc = "Build with C++20" })
	end
	
	-- Debug system (integrated debugging) - conditional loading
	map("n", prefix .. "db", function() M.debug_application() end, { desc = "Debug Qt App" })
	map("n", prefix .. "da", function() M.attach_to_process() end, { desc = "Attach to Qt Process" })
	
	-- Configuration and Standards
	if preset == 'full' then
		map("n", prefix .. "sc", function() M.show_current_config() end, { desc = "Show Current Config" })
		map("n", prefix .. "ss", function() M.select_cxx_standard() end, { desc = "Select C++ Standard" })
		map("n", prefix .. "sr", function() M.reconfigure_project() end, { desc = "Reconfigure Project" })
	end
	
	-- File-specific keymaps (context-aware)
	local function setup_ui_file_keymaps()
		local bufnr = vim.api.nvim_get_current_buf()
		local filename = vim.api.nvim_buf_get_name(bufnr)
		
		if filename:match("%.ui$") then
			-- UI file specific keymaps
			map("n", "<leader>gd", function() M.open_designer(filename) end, { buffer = bufnr, desc = "Open in Designer" })
			map("n", "<leader>gc", function() M.create_class_from_ui_file(filename) end, { buffer = bufnr, desc = "Generate Class" })
		elseif filename:match("%.h$") or filename:match("%.cpp$") then
			-- C++ file specific keymaps
			map("n", "<leader>gu", function() M.find_and_open_ui() end, { buffer = bufnr, desc = "Find & Open UI" })
		end
	end
	
	-- Auto setup file-specific keymaps
	vim.api.nvim_create_autocmd({"BufEnter", "FileType"}, {
		pattern = {"*.ui", "*.h", "*.cpp"},
		callback = setup_ui_file_keymaps
	})
end

-- Quick build and run (NF5 optimization)
function M.quick_build_and_run()
	local build_manager = require("qt-assistant.core.build_manager")
	build_manager.select_build_system(function()
		local root = require('qt-assistant.core.config').get().project_root
		build_manager.build_project(nil, {
			on_success = function()
				if require('qt-assistant.core.config').get().project_root == root then
					build_manager.run_project()
				end
			end,
		})
	end)
end

-- Create class from current UI file
function M.create_class_from_current_ui()
	local current_file = vim.fn.expand('%:p')
	
	if not current_file:match("%.ui$") then
		vim.notify("❌ Current file is not a UI file", vim.log.levels.ERROR)
		return
	end
	
	-- Extract class name from UI file
	local designer = require("qt-assistant.core.designer")
	local ui_info = designer.analyze_ui_file(current_file)
	
	if ui_info.class_name and ui_info.class_name ~= "" then
		local class_type = M.determine_class_type_from_ui(ui_info)
		M.create_class_from_ui(vim.fn.fnamemodify(current_file, ":t"), ui_info.class_name)
	else
		vim.notify("❌ Could not determine class name from UI file", vim.log.levels.ERROR)
	end
end

-- Find and open corresponding UI file
function M.find_and_open_ui()
    local current_file = vim.fn.expand('%:p')
    local base_name = vim.fn.fnamemodify(current_file, ':t:r')
    local designer = require('qt-assistant.core.designer')

    designer.find_ui_files_async(nil, function(ui_files)
        for _, ui_info in ipairs(ui_files) do
            if ui_info.name == base_name or ui_info.class_name == base_name then
                M.open_designer(ui_info.path)
                return
            end
        end
        vim.notify('No corresponding UI file found for: ' .. base_name,
            vim.log.levels.WARN)
    end)
end

-- ==================== Core Functions ====================

-- Show main interface
function M.show_main_interface()
	local ui = require("qt-assistant.ui")
	ui.show_main_interface()
end

-- Project Management
function M.new_project_interactive()
	vim.ui.input({ prompt = 'Project name: ' }, function(name)
		if name and name ~= "" then
			local labels = {
				'Qt Widgets App',
				'Qt Quick App',
				'Console App',
				'Static Library',
				'Shared Library',
				'Plugin Module'
			}
			local types = {
				'widget_app',
				'quick_app',
				'console_app',
				'static_lib',
				'shared_lib',
				'plugin'
			}

			vim.ui.select(labels, {
				prompt = 'Select project type:'
			}, function(choice, idx)
				if not choice or not idx then
					return
				end
				local project_manager = require('qt-assistant.core.project_manager')
				project_manager.new_project_interactive_preset(name, types[idx])
			end)
		end
	end)
end

function M.open_project_interactive()
    local history = require('qt-assistant.core.history')
    local project_manager = require('qt-assistant.core.project_manager')

    -- Re-opening the picker invalidates any older search callback.
    project_manager.cancel_project_discovery()

    local function prompt_for_path(default_path)
        vim.ui.input({
            prompt = 'Project path: ',
            default = default_path or vim.fn.getcwd(),
            completion = 'dir',
        }, function(path)
            if path and path ~= '' then M.open_project(path) end
        end)
    end

    local function normalize_path(path)
        if not path or path == '' then return nil end
        local absolute = vim.fs.normalize(vim.fn.fnamemodify(path, ':p'))
        if absolute ~= '/' and not absolute:match('^%a:[/\\]$') then
            absolute = absolute:gsub('[/\\]+$', '')
        end
        return absolute
    end

    local show_picker
    show_picker = function(discovered)
        local items, seen = {}, {}
        local function add_item(path, source)
            local absolute = normalize_path(path)
            if not absolute then return end
            local key = absolute:lower()
            if seen[key] then return end
            seen[key] = true
            table.insert(items, {
                label = absolute .. (source and ' (' .. source .. ')' or ''),
                path = absolute,
            })
        end

        for _, path in ipairs(history.get_recent_projects()) do add_item(path) end
        for _, path in ipairs(discovered or {}) do add_item(path, 'auto') end

        table.insert(items, { label = '[Search projects in a directory...]', action = 'search' })
        table.insert(items, { label = '[Browse for another project...]', action = 'browse' })

        -- The picker appears immediately. No directory walk runs on this path.
        vim.ui.select(items, {
            prompt = 'Open Qt project:',
            format_item = function(item) return item.label end,
        }, function(choice)
            if not choice then return end
            if choice.path then
                M.open_project(choice.path)
            elseif choice.action == 'browse' then
                prompt_for_path()
            elseif choice.action == 'search' then
                vim.ui.input({
                    prompt = 'Search projects under: ',
                    default = vim.fn.getcwd(),
                    completion = 'dir',
                }, function(root)
                    if not root or root == '' then return end
                    vim.notify('Qt Assistant: scanning projects (you can keep editing)...',
                        vim.log.levels.INFO)
                    project_manager.discover_projects_async({
                        paths = { root }, limit = 20, depth = 3,
                    }, function(projects, stats)
                        if #projects == 0 then
                            vim.notify('No projects found under: ' .. root, vim.log.levels.WARN)
                        elseif stats.truncated then
                            vim.notify('Project search reached its limit; showing partial results.',
                                vim.log.levels.INFO)
                        end
                        show_picker(projects)
                    end)
                end)
            end
        end)
    end

    show_picker()
end

function M.new_project(name, template_type, root_dir)
	local project_manager = require("qt-assistant.core.project_manager")
	project_manager.new_project(name, template_type, nil, root_dir)
end

function M.open_project(path)
	local project_manager = require("qt-assistant.core.project_manager")
	return project_manager.open_project(path)
end

-- UI Designer Integration
function M.create_new_ui_interactive()
	vim.ui.input({ prompt = 'UI filename: ' }, function(filename)
		if not filename or filename == "" then
			return
		end

		local default_dir = require("qt-assistant.core.project_layout").ui_dir(M.get_config().project_root)
		vim.ui.input({
			prompt = 'Target directory for UI file:',
			default = default_dir,
			completion = 'dir'
		}, function(dir_choice)
			if dir_choice == nil then
				return
			end
			local target_dir = dir_choice ~= '' and vim.fs.normalize(dir_choice) or default_dir
			M.create_new_ui(filename, target_dir)
		end)
	end)
end

function M.create_new_ui(filename, target_dir)
	local designer = require("qt-assistant.core.designer")
	designer.create_new_ui(filename, target_dir)
end

function M.edit_ui_file(filename)
	local designer = require("qt-assistant.core.designer")
	designer.edit_ui_file(filename)
end

function M.open_designer(ui_file)
	local designer = require("qt-assistant.core.designer")
	designer.open_designer(ui_file)
end

function M.get_ui_files_for_completion()
	local designer = require("qt-assistant.core.designer")
	return designer.get_ui_files_for_completion()
end

-- Class Creation
function M.create_class_interactive(fixed_type)
	vim.ui.input({ prompt = 'Class name: ' }, function(class_name)
		if class_name and class_name ~= "" then
			if fixed_type then return M.create_class(class_name, fixed_type) end
			local labels = {
				'Main Window',
				'Dialog',
				'Widget',
				'Data Model',
				'Item Delegate',
				'Thread',
				'Utility',
				'Singleton',
				'Plain C++ Class',
				'Header Only'
			}
			local types = {
				'main_window',
				'dialog',
				'widget',
				'model',
				'delegate',
				'thread',
				'utility',
				'singleton',
				'plain',
				'header'
			}

			vim.ui.select(labels, {
				prompt = 'Select class type:'
			}, function(choice, idx)
				if choice then
					M.create_class(class_name, types[idx])
				end
			end)
		end
	end)
end

function M.create_class(class_name, class_type, options)
	if not class_name or class_name == "" then
		vim.notify("Error: Class name is required", vim.log.levels.ERROR)
		return
	end

	local root = M.get_config().project_root
	local layout = require("qt-assistant.core.project_layout")
	if layout.prompt_if_ambiguous(root, function() M.create_class(class_name, class_type, options) end) then return end
	if layout.backend(root) and not (options and options.module) then
		return layout.choose_module(root, function(module)
			if module then M.create_class(class_name, class_type, vim.tbl_extend("force", options or {}, { module = module })) end
		end)
	end
	local core = require("qt-assistant.core.class")
	local success, error_msg = core.create_qt_class(class_name, class_type, options or {})

	if success then
		vim.notify(string.format("Successfully created %s class: %s", class_type, class_name), vim.log.levels.INFO)
	else
		vim.notify(string.format("Error creating class: %s", error_msg), vim.log.levels.ERROR)
	end
end

function M.create_class_from_ui(ui_file, class_name)
	local core = require("qt-assistant.core.class")
	local designer = require("qt-assistant.core.designer")
	
	-- Find UI file
	local project_root = M.get_config().project_root
	local system = require('qt-assistant.core.system')
	
	local ui_file_path = nil
	local is_direct = ui_file:match("^%a:[/\\]")
		or ui_file:match("^[/\\]")
		or vim.fn.filereadable(ui_file) == 1
	if is_direct then
		ui_file_path = ui_file
	else
		local possible_paths = {
			system.join_path(project_root, "ui", ui_file),
			system.join_path(project_root, ui_file),
			system.join_path(vim.fn.getcwd(), ui_file)
		}
		
		for _, path in ipairs(possible_paths) do
			if vim.fn.filereadable(path) == 1 then
				ui_file_path = path
				break
			end
		end
	end
	
	if not ui_file_path then
		vim.notify("UI file not found: " .. ui_file, vim.log.levels.ERROR)
		return false
	end
	local layout = require("qt-assistant.core.project_layout")
	local backend = layout.backend(project_root)
	local module
	if backend then
		module = layout.target_for_file(project_root, vim.fn.fnamemodify(ui_file_path, ":p"))
		if not module or not vim.tbl_contains(layout.modules(project_root), module) then
			vim.notify("请在所属模块目录中打开 .ui 文件。", vim.log.levels.ERROR)
			return false
		end
	end
	
	-- Analyze UI file
	local ui_info = designer.analyze_ui_file(ui_file_path)
	if not ui_info.class_name or ui_info.class_name == "" then
		vim.notify("Could not determine class name from UI file", vim.log.levels.ERROR)
		return false
	end
	
	-- Use UI class name if no class name provided
	if not class_name or class_name == "" then
		class_name = ui_info.class_name
	end
	
	-- Determine class type from UI
	local class_type = M.determine_class_type_from_ui(ui_info)
	
	-- The project build generates ui_<file stem>.h via AUTOUIC.
	
	-- Create class with UI integration
	local success, error_msg = core.create_qt_class(class_name, class_type, {
		module = module,
		ui_file = ui_file_path,
		ui_class_name = ui_info.class_name,
		include_ui = true
	})
	
	if success then
		vim.notify(string.format("Successfully created %s class from UI file: %s", class_type, class_name), vim.log.levels.INFO)
		
	else
		vim.notify(string.format("Error creating class from UI: %s", error_msg), vim.log.levels.ERROR)
	end
	
	return success
end

-- Context keymap for .ui buffers. Accepts an absolute path from the current buffer.
function M.create_class_from_ui_file(ui_file)
	if not ui_file or ui_file == "" then
		return M.create_class_from_current_ui()
	end
	return M.create_class_from_ui(ui_file)
end

-- Build Management
function M.build_project(build_type)
    local profiles = require("qt-assistant.core.profiles")
    if profiles.default_build(profiles.root(), build_type) then return true end
    local build_manager = require("qt-assistant.core.build_manager")
    return build_manager.select_build_system(function()
        if build_type then
            local mode = require("qt-assistant.core.build_mode")
            if not mode.set(M.get_config().project_root, build_type) then return end
        end
        return build_manager.build_project(build_type)
    end)
end

function M.select_build_mode()
	require("qt-assistant.core.build_mode").select()
end

-- 事件管理 / 绑定导航（对齐 wpf-assistant :WpfEvents / <leader>WS）
function M.show_events()
	require("qt-assistant.core.events_manager").show()
end

function M.jump_to_slot()
	return require("qt-assistant.core.events_manager").jump_to_slot()
end

function M.locate_control()
	return require("qt-assistant.core.events_manager").locate_control()
end

function M.check_connections()
	return require("qt-assistant.core.events_manager").check()
end

function M.disconnect_connection()
	return require("qt-assistant.core.events_manager").disconnect()
end

-- 控件插入 / 管理（对齐 wpf-assistant :WpfInsertWidget / <leader>Wi）
function M.insert_widget()
	require("qt-assistant.core.widgets").insert()
end

function M.show_widgets()
	return require("qt-assistant.core.widgets").show()
end

function M.widget_properties()
	return require("qt-assistant.core.widgets").properties()
end

function M.run_project()
	local build_manager = require("qt-assistant.core.build_manager")
	build_manager.run_project()
end

function M.install_project(prefix)
	local build_manager = require("qt-assistant.core.build_manager")
	build_manager.install_project(prefix)
end

function M.package_project()
	local build_manager = require("qt-assistant.core.build_manager")
	build_manager.package_project()
end

function M.clean_project()
	local build_manager = require("qt-assistant.core.build_manager")
	build_manager.clean_project()
end

-- Debug Management
function M.debug_application()
	local debug_ok, debug = pcall(require, "qt-assistant.core.debug")
	if debug_ok then
		debug.debug_application()
	else
		vim.notify("❌ Debug module not available", vim.log.levels.ERROR)
	end
end

function M.attach_to_process()
	local debug_ok, debug = pcall(require, "qt-assistant.core.debug")
	if debug_ok then
		debug.attach_to_process()
	else
		vim.notify("❌ Debug module not available", vim.log.levels.ERROR)
	end
end

function M.show_debug_status()
	local debug_ok, debug = pcall(require, "qt-assistant.core.debug")
	if debug_ok then
		debug.show_debug_status()
	else
		vim.notify("❌ Debug module not available", vim.log.levels.ERROR)
	end
end

-- ==================== Helper Functions ====================

-- Determine class type from UI file
function M.determine_class_type_from_ui(ui_info)
	if not ui_info.widgets or #ui_info.widgets == 0 then
		return "widget"
	end
	
	for _, widget in ipairs(ui_info.widgets) do
		if widget.class == "QMainWindow" then
			return "main_window"
		elseif widget.class == "QDialog" then
			return "dialog"
		elseif widget.class == "QWidget" then
			return "widget"
		end
	end
	
	return "widget"
end

-- Compile UI file with uic (enhanced error handling)
function M.compile_ui_file(ui_file_path)
	local system = require('qt-assistant.core.system')
	local file_manager = require('qt-assistant.core.file_manager')
	
	-- Validate input
	if not ui_file_path or ui_file_path == "" then
		vim.notify("❌ UI file path is required", vim.log.levels.ERROR)
		return false
	end
	
	if not file_manager.file_exists(ui_file_path) then
		vim.notify("❌ UI file not found: " .. ui_file_path, vim.log.levels.ERROR)
		return false
	end
	
	-- Find uic tool with helpful error message
	local uic_path = system.find_qt_tool("uic")
	if not uic_path then
		local os_type = system.get_os()
		local install_hint = ""
		
		if os_type == 'linux' then
			install_hint = "\n💡 Try: sudo apt install qt6-dev-tools or qttools5-dev-tools"
		elseif os_type == 'macos' then
			install_hint = "\n💡 Try: brew install qt@6 or qt@5"
		else
			install_hint = "\n💡 Ensure Qt development tools are installed and in PATH"
		end
		
		vim.notify("❌ uic tool not found." .. install_hint, vim.log.levels.ERROR)
		return false
	end
	
	-- Determine output path
	local project_root = M.get_config().project_root
	local ui_filename = vim.fn.fnamemodify(ui_file_path, ":t:r")
	local output_file = system.join_path(project_root, "include", "ui_" .. ui_filename .. ".h")
	
	-- Ensure include directory exists
	local include_dir = vim.fn.fnamemodify(output_file, ":h")
	local success, error_msg = file_manager.ensure_directory_exists(include_dir)
	if not success then
		vim.notify("❌ Failed to create include directory: " .. error_msg, vim.log.levels.ERROR)
		return false
	end
	
	-- Validate write permissions
	local test_file = include_dir .. "/.write_test"
	local test_success = file_manager.write_file(test_file, "test")
	if test_success then
		os.remove(test_file)
	else
		vim.notify("❌ No write permission to include directory: " .. include_dir, vim.log.levels.ERROR)
		return false
	end
	
	-- Run uic command with detailed error handling
	local cmd = {uic_path, "-o", output_file, ui_file_path}
	
	vim.notify("🔧 Compiling UI file with uic...", vim.log.levels.INFO)
	
	local error_output = {}
	
	local job_id = vim.fn.jobstart(cmd, {
		on_stdout = function(_, data)
			if data and #data > 0 then
				for _, line in ipairs(data) do
					if line and line ~= "" then
						vim.schedule(function()
							print("uic: " .. line)
						end)
					end
				end
			end
		end,
		on_stderr = function(_, data)
			if data and #data > 0 then
				for _, line in ipairs(data) do
					if line and line ~= "" then
						table.insert(error_output, line)
						vim.schedule(function()
							vim.notify("uic Error: " .. line, vim.log.levels.ERROR)
						end)
					end
				end
			end
		end,
		on_exit = function(_, exit_code)
			vim.schedule(function()
				if exit_code == 0 then
					-- Verify output file was created
					if file_manager.file_exists(output_file) then
						vim.notify("✅ Successfully compiled UI file to: " .. vim.fn.fnamemodify(output_file, ":t"), vim.log.levels.INFO)
					else
						vim.notify("❌ uic completed but output file not found", vim.log.levels.ERROR)
					end
				else
					local error_summary = #error_output > 0 and table.concat(error_output, " | ") or "Unknown error"
					vim.notify("❌ uic compilation failed (exit code: " .. exit_code .. ")\n💡 " .. error_summary, vim.log.levels.ERROR)
				end
			end)
		end
	})
	
	if job_id <= 0 then
		vim.notify("❌ Failed to start uic command. Check tool permissions.", vim.log.levels.ERROR)
		return false
	end
	
	return true
end

local qt_help_default_descriptions = {
    ['Qt Assistant'] = true, ['Qt Docs (offline, <cword>)'] = true,
    ['New Qt Project (Interactive)'] = true, ['New Qt Project (Quick C++17)'] = true,
    ['Open Qt Project'] = true, ['Qt Designer'] = true,
    ['Qt 信号槽绑定'] = true,
    ['New UI File'] = true, ['Select UI File'] = true,
    ['Create Qt Class'] = true, ['Create Class from Current UI'] = true,
    ['Qt 运行输出'] = true,
    ['Build Project'] = true, ['Run Project'] = true,
    ['Quick Build & Run'] = true,
    ['Build with C++11'] = true, ['Build with C++14'] = true,
    ['Build with C++17'] = true, ['Build with C++20'] = true,
    ['Debug Qt App'] = true, ['Attach to Qt Process'] = true,
    ['Show Current Config'] = true, ['Select C++ Standard'] = true,
    ['Reconfigure Project'] = true, ['Open in Designer'] = true,
    ['Generate Class'] = true, ['Find & Open UI'] = true,
}

local function qt_help_key_display(lhs)
    local translated = vim.fn.keytrans(lhs)
    local leader = vim.g.mapleader or '\\'
    if leader == ' ' then
        if translated:sub(1, 7) == '<Space>' then
            return '<leader>' .. translated:sub(8)
        elseif translated:sub(1, 1) == ' ' then
            return '<leader>' .. translated:sub(2)
        end
    elseif translated:sub(1, #leader) == leader then
        return '<leader>' .. translated:sub(#leader + 1)
    end
    return translated
end

-- Return only shortcuts that are really mapped in the current Neovim instance.
-- This avoids advertising the plugin's old <leader>q keys when the host uses Q.
function M.get_help_keymaps()
    local config = require('qt-assistant.core.config').get()
    local result, seen = {}, {}

    local function collect(mappings, scope)
        for _, km in ipairs(mappings or {}) do
            local rhs = (km.rhs or ''):lower()
            local desc = km.desc or ''
            local command_map = rhs:match('^<cmd>qt[%w_]+') or rhs:match('^:qt[%w_]+')
            local qt_desc = desc:match('^Qt[%s:]') or desc:match('^Qt助手')
            local built_in = config.enable_default_keymaps
                and qt_help_default_descriptions[desc]
            if desc ~= '' and (command_map or qt_desc or built_in) then
                local key = qt_help_key_display(km.lhs or '')
                local id = scope .. ':' .. key
                if not seen[id] then
                    seen[id] = true
                    table.insert(result, { key = key, desc = desc, scope = scope })
                end
            end
        end
    end

    collect(vim.api.nvim_get_keymap('n'), 'global')
    collect(vim.api.nvim_buf_get_keymap(0, 'n'), 'buffer')
    table.sort(result, function(a, b)
        if a.scope ~= b.scope then return a.scope < b.scope end
        return a.key < b.key
    end)
    return result
end

-- Show help
function M.show_help()
	local config = require('qt-assistant.core.config').get()
	local preset = (config.keymaps and config.keymaps.preset) or 'minimal'
	preset = tostring(preset):lower()

	local help_text = {
		"=== Qt Assistant - Essential Commands ===",
        "  :QtReference  构建参考手册    K 在构建文件中查询光标下的名称",
        "  :QtSettings   配置中心     :QtWizard   新增方案     :QtProfiles   方案管理",
        "  :QtGuide      中文指南     g? 打开指南    :QtGuide xmake / cmake / ps1",
		"",
		"Project Management:",
		"  :QtNewProject <name> <type>  - Create new Qt project",
		"  :QtOpenProject [path]        - Open Qt project",
		"",
		"Multi-Module Projects:",
		"  :QtSelectBuildSystem [cmake|xmake] - Switch build system",
		"  :QtAddThirdParty              - Add package, source, SDK or headers",
		"  :QtThirdPartyList / :QtRemoveThirdParty",
		"  :QtThirdPartySync / :QtThirdPartyDoctor",
		"  :QtAddModule <name> <type>   - Add module to project",
		"  :QtAddModule                 - Interactive module creation",
		"",
		"Widgets and forms:",
		"  :QtInsertWidget              - Edit properties and preview the layout",
		"  :QtInsertWidget!             - Full wizard, dynamic widgets and external forms",
		"  :QtWidgetProperties         - Edit widget and layout properties in .ui or C++",
		"  :QtWidgets                   - Manage widgets (g for runtime changes)",
		"  :QtDocs [symbol]             - Read offline Qt documentation",
		"  :QtConnect [widget]         - Bind signal to slot",
		"  :QtNewUi <filename>          - Create new UI file",
		"  :QtEditUi [filename]         - Edit existing UI file",
		"  :QtDesigner [file]           - Open Qt Designer",
		"",
		"Class Generation:",
		"  :QtCreateClass <name> <type> - Create Qt class",
		"  :QtCreateClass <name> <type> <ui> - Create class from UI file",
		"",
		"Build System (CMake, qmake, or xmake):",
		"  :QtBuild                     - Build project",
		"  :QtStop                      - Stop running program",
		"  :QtRestart                   - Restart program",
		"  :QtRunStatus                 - Show run status and PID",
		"  :QtOutput                    - Show recent Qt output",
		"  :QtRun                       - Run project",
		"  :QtClean                     - Clean project",
		"  :QtInstall [prefix]           - Install (CMake or xmake)",
		"  :QtPackage                    - Package (CMake: CPack, qmake: zip build dir)",
		"  :QtScripts                    - Project script manager",
		"",
		"CMake Management:",
		"  :QtCMakePresets              - Generate CMakePresets.json",
		"  :QtBuildPreset [preset]      - Build with CMake preset",
		"  :QtCMakeFormat               - Format CMakeLists.txt",
		"  :QtCMakeBackup               - Backup CMakeLists.txt",
		"",
		"Debug System (requires nvim-dap):",
		"  :QtDebugSetup                - Setup debugging environment",
		"  :QtDebug                     - Debug Qt application",
		"  :QtDebugAttach               - Attach to running Qt process", 
		"  :QtDebugStatus               - Show debug configuration",
		"",
		"Project Types: widget_app, quick_app, console_app, static_lib, shared_lib, plugin",
		"Class Types: main_window, dialog, widget, model, delegate, thread, utility, singleton"
	}

    table.insert(help_text, 1, config.enable_default_keymaps
        and '(Keymaps: built-in ' .. preset .. ')'
        or '(Keymaps: host-defined; built-in shortcuts disabled)')
    table.insert(help_text, '')
    table.insert(help_text, 'Active Qt keymaps (read from Neovim):')
    local mappings = M.get_help_keymaps()
    if #mappings == 0 then
        table.insert(help_text, '  No Qt shortcuts registered. Use the commands above.')
    else
        for _, item in ipairs(mappings) do
            local scope = item.scope == 'buffer' and ' [current buffer]' or ''
            table.insert(help_text,
                string.format('  %-22s - %s%s', item.key, item.desc, scope))
        end
    end
    table.insert(help_text, '')
    table.insert(help_text, 'Press q or Esc to close. Scroll with j/k or Ctrl-d/Ctrl-u.')

	local buf = vim.api.nvim_create_buf(false, true)
	vim.api.nvim_buf_set_lines(buf, 0, -1, false, help_text)
	
	local width = math.max(1, math.min(88, vim.o.columns - 4))
	local height = math.max(1, math.min(#help_text, 25, vim.o.lines - 4))
	
	local win_config = {
		relative = "editor",
		width = width,
		height = height,
		col = math.floor((vim.o.columns - width) / 2),
		row = math.floor((vim.o.lines - height) / 2),
		style = "minimal",
		border = "rounded",
		title = " Qt Assistant Help ",
		title_pos = "center"
	}
	
	local win = vim.api.nvim_open_win(buf, true, win_config)
	vim.wo[win].wrap = true
	vim.api.nvim_win_set_option(win, "number", false)
	vim.api.nvim_win_set_option(win, "relativenumber", false)
	vim.api.nvim_buf_set_option(buf, "modifiable", false)
	
	vim.keymap.set("n", "g?", function()
        vim.api.nvim_win_close(win, true)
        require("qt-assistant.ui.guide").open()
    end, {buffer=buf, desc="Qt 项目指南"})
    -- Close with q or Esc
	vim.api.nvim_buf_set_keymap(buf, "n", "q", "<cmd>close<cr>", { noremap = true, silent = true })
	vim.api.nvim_buf_set_keymap(buf, "n", "<Esc>", "<cmd>close<cr>", { noremap = true, silent = true })
end

-- Quick project creation with C++17 default
function M.new_project_quick()
	vim.notify(
		"Quick project mode: creates a widget_app with C++17 defaults (no prompts). Use <leader>qp or :QtNewProject for interactive test/C++ selection.",
		vim.log.levels.INFO
	)
	local project_name = vim.fn.input("Project name: ")
	if project_name == "" then
		vim.notify("Project name cannot be empty", vim.log.levels.ERROR)
		return
	end

	local base_dir = vim.fs.normalize(vim.fn.getcwd())
	vim.ui.input({
		prompt = "Project location (directory): ",
		default = base_dir,
		completion = 'dir'
	}, function(dir_input)
		if dir_input == nil then
			return
		end

		local target_root = dir_input ~= '' and vim.fs.normalize(dir_input) or base_dir
		local project_manager = require('qt-assistant.core.project_manager')
		project_manager.new_project(project_name, "widget_app", "17", target_root)
	end)
end

-- Build with specific C++ standard
function M.build_with_std(cxx_standard)
	if vim.fn.has('win32') == 1 or vim.fn.has('win64') == 1 then
		-- Windows: use batch script with C++ standard
		local cmd = string.format('build.bat Debug %s', cxx_standard)
		vim.notify(string.format("Building with C++%s...", cxx_standard), vim.log.levels.INFO)
		vim.fn.system(cmd)
	else
		-- Unix: use cmake directly
		local build_manager = require('qt-assistant.core.build_manager')
		build_manager.build_project()
		vim.notify(string.format("Building with C++%s...", cxx_standard), vim.log.levels.INFO)
	end
end

-- Show current project configuration
function M.show_current_config()
	local lines = {
		"=== Qt Project Configuration ===",
		"",
	}
	
	-- Try to read CMakeCache.txt
	local cache_file = "build/CMakeCache.txt"
	if vim.fn.filereadable(cache_file) == 1 then
		local cache_content = vim.fn.readfile(cache_file)
		local cxx_standard = "Not found"
		local qt_version = "Not found"
		local build_type = "Not found"
		
		for _, line in ipairs(cache_content) do
			if line:match("CMAKE_CXX_STANDARD:STRING=") then
				cxx_standard = "C++" .. line:gsub(".*=", "")
			elseif line:match("CMAKE_BUILD_TYPE:STRING=") then
				build_type = line:gsub(".*=", "")
			elseif line:match("Qt.*_VERSION:STRING=") then
				qt_version = line:gsub(".*=", "")
			end
		end
		
		table.insert(lines, "C++ Standard: " .. cxx_standard)
		table.insert(lines, "Qt Version: " .. qt_version)
		table.insert(lines, "Build Type: " .. build_type)
	else
		table.insert(lines, "No build configuration found")
		table.insert(lines, "Run build command to configure project")
	end
	
	local build_manager = require("qt-assistant.core.build_manager")
	table.insert(lines, "Build system: " .. (build_manager.detect_build_system() or "none"))
	table.insert(lines, "")
	table.insert(lines, "Project Root: " .. vim.fn.getcwd())
	require("qt-assistant.ui").show_info_window(lines)
end

-- Select C++ standard interactively
function M.select_cxx_standard()
	local standards = {"11", "14", "17", "20", "23", "26"}
	local choices = {
		"Select C++ Standard:",
		"1. C++11 (Qt5 compatible)",
		"2. C++14 (Qt5 compatible)", 
		"3. C++17 (Qt5/Qt6 compatible, recommended)",
		"4. C++20 (Modern C++, Qt6 preferred)",
		"5. C++23 (Modern standard)",
		"6. C++26 (Latest preview)"
	}
	
	local choice = vim.fn.inputlist(choices)
	if choice >= 1 and choice <= #standards then
		local std = standards[choice]
		vim.notify(string.format("Selected C++%s - Use build commands to apply", std), vim.log.levels.INFO)
		return std
	end
	return nil
end

-- Reconfigure project with new settings
function M.reconfigure_project()
	local choice = vim.fn.inputlist({
		"Reconfigure project:",
		"1. Reconfigure with current settings",
		"2. Reconfigure with new C++ standard", 
		"3. Clean and reconfigure"
	})
	
	if choice == 1 then
		-- Simple reconfigure
		local cmd = "cd build && cmake .."
		vim.fn.system(cmd)
		vim.notify("Project reconfigured", vim.log.levels.INFO)
	elseif choice == 2 then
		-- Reconfigure with new C++ standard
		local std = M.select_cxx_standard()
		if std then
			local cmd = string.format("cd build && cmake .. -DCMAKE_CXX_STANDARD=%s", std)
			vim.fn.system(cmd)
			vim.notify(string.format("Project reconfigured with C++%s", std), vim.log.levels.INFO)
		end
	elseif choice == 3 then
		-- Clean and reconfigure
		if vim.fn.has('win32') == 1 or vim.fn.has('win64') == 1 then
			vim.fn.system('clean.bat')
		else
			vim.fn.system('rm -rf build && mkdir build')
		end
		vim.notify("Project cleaned and will be reconfigured on next build", vim.log.levels.INFO)
	end
end

-- Generate project documentation
-- 生成项目文档
function M.generate_documentation(doc_type, output_file)
	local templates = require('qt-assistant.core.templates')
	templates.init()
	local file_manager = require('qt-assistant.core.file_manager')
	
	doc_type = doc_type or "project_doc"
	
	-- Get template
	local template_name = doc_type
	local variables = {
		PROJECT_NAME = vim.fn.fnamemodify(vim.fn.getcwd(), ":t"),
		VERSION = "1.0.0",
		AUTHOR = vim.fn.getenv("USER") or "Your Name",
		DATE = os.date("%Y-%m-%d"),
		DESCRIPTION = "Qt project description",
		QT_VERSION = "6.x",
		COMPILER = "MSVC/GCC/Clang",
		CXX_STANDARD = "C++17",
		QT_MODULES = "Core Gui Widgets",
		THIRD_PARTY_LIBS = "See third_party/ directory",
		REPO_URL = "",
		EXAMPLE_CODE = "// TODO: Add example code",
		CONFIG_OPTIONS = "// TODO: Add configuration options",
		LICENSE = "MIT",
		EMAIL = ""
	}
	
	local content = templates.render_template(template_name, variables)
	if not content then
		vim.notify("Documentation template not found: " .. template_name, vim.log.levels.ERROR)
		return false
	end
	
	-- Determine output file
	if not output_file then
		local config = M.get_config()
		local doc_dir = config.documentation and config.documentation.output_dir or "docs"
		local project_root = file_manager.get_project_root()
		
		-- Ensure docs directory exists
		local doc_path = require('qt-assistant.core.system').join_path(project_root, doc_dir)
		if vim.fn.isdirectory(doc_path) == 0 then
			vim.fn.mkdir(doc_path, "p")
		end
		
		local filename_map = {
			project_doc = "PROJECT.md",
			api_doc = "API.md",
			module_doc = "MODULE.md",
			third_party_lib_doc = "THIRD_PARTY.md"
		}
		
		output_file = require('qt-assistant.core.system').join_path(doc_path, filename_map[doc_type] or "README.md")
	end
	
	-- Write documentation
	local success = file_manager.write_file(output_file, content)
	if success then
		vim.notify(string.format("Generated %s documentation: %s", doc_type, output_file), vim.log.levels.INFO)
		-- Open the generated file
		vim.cmd(string.format("edit %s", output_file))
	else
		vim.notify("Failed to generate documentation", vim.log.levels.ERROR)
	end
	
	return success
end

-- Add third-party library configuration
-- 添加第三方库配置
function M.add_third_party_library()
	local root = M.get_config().project_root
	local layout = require("qt-assistant.core.project_layout")
	if layout.prompt_if_ambiguous(root, M.add_third_party_library) then return end
	local backend = layout.backend(root)
	if backend then return require("qt-assistant.core.third_party").wizard(root) end
	if require("qt-assistant.core.build_manager").detect_build_system(root) == "xmake" then
		vim.notify("请在根 Xmake 脚本声明 add_requires()，并在使用依赖的目标登记 add_packages()。", vim.log.levels.WARN)
		return
	end
	vim.ui.input({
		prompt = "Library name: "
	}, function(lib_name)
		if not lib_name or lib_name == "" then
			return
		end
		
		vim.ui.input({
			prompt = "Library path (relative to project root): ",
			default = "third_party/" .. lib_name
		}, function(lib_path)
			if not lib_path or lib_path == "" then
				lib_path = "third_party/" .. lib_name
			end
			
			vim.ui.input({
				prompt = "Include directory (relative to library path): ",
				default = "include"
			}, function(include_dir)
				if not include_dir or include_dir == "" then
					include_dir = "include"
				end
				
				vim.ui.input({
					prompt = "Library directory (relative to library path): ",
					default = "lib"
				}, function(lib_dir)
					if not lib_dir or lib_dir == "" then
						lib_dir = "lib"
					end
					
					local lib_config = {
						path = lib_path,
						include_dir = include_dir,
						lib_dir = lib_dir,
						use_find_package = false,
						required = false
					}
					
					-- Add to CMakeLists.txt
					local cmake = require('qt-assistant.core.cmake')
					local success = cmake.add_third_party_library(lib_name, lib_config)
					
					if success then
						vim.notify(string.format("Added third-party library: %s", lib_name), vim.log.levels.INFO)
					end
				end)
			end)
		end)
	end)
end

-- Create third-party CMake configuration file
-- 创建第三方库CMake配置文件
function M.create_third_party_cmake()
	local cmake = require('qt-assistant.core.cmake')
	cmake.create_third_party_cmake_file()
end

-- Generate third-party library documentation
-- 生成第三方库集成文档
function M.generate_third_party_doc()
	M.generate_documentation("third_party_lib_doc")
end

return M
