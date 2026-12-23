-- Qt Assistant Plugin - 用户界面模块
-- User interface module

local M = {}

-- 获取插件配置
local function get_config()
    return require('qt-assistant.core.config').get()
end

-- 获取类类型信息。声明在使用它的界面函数之前，避免被当成全局查找。
local function get_class_type_info(class_type)
    local class_info = {
        main_window = {
            name = "Main Window",
            description = "继承自QMainWindow的主窗口类",
            base_class = "QMainWindow",
            files = {"header", "source", "ui"}
        },
        dialog = {
            name = "Dialog",
            description = "继承自QDialog的对话框类",
            base_class = "QDialog",
            files = {"header", "source", "ui"}
        },
        widget = {
            name = "Widget",
            description = "继承自QWidget的自定义控件类",
            base_class = "QWidget",
            files = {"header", "source"}
        },
        model = {
            name = "Data Model",
            description = "继承自QAbstractItemModel的数据模型类",
            base_class = "QAbstractItemModel",
            files = {"header", "source"}
        },
        delegate = {
            name = "Item Delegate",
            description = "继承自QStyledItemDelegate的代理类",
            base_class = "QStyledItemDelegate",
            files = {"header", "source"}
        },
        thread = {
            name = "Thread",
            description = "继承自QThread的线程类",
            base_class = "QThread",
            files = {"header", "source"}
        },
        utility = {
            name = "Utility",
            description = "实用工具类",
            base_class = "QObject",
            files = {"header", "source"}
        },
        singleton = {
            name = "Singleton",
            description = "单例模式类",
            base_class = "QObject",
            files = {"header", "source"}
        }
    }
    return class_info[class_type] or {}
end

-- Close the menu first so commands see the original file, cursor and project.
function M.show_main_interface()
    local api = vim.api
    local qt = require("qt-assistant")
    local file = api.nvim_buf_get_name(0)
    local function standard(version)
        return function() qt.build_with_std(version) end
    end
    local columns = {
        {
            { "i", "添加控件", qt.insert_widget },
            { "I", "管理控件", qt.show_widgets },
            { "v", "控件与布局属性", qt.widget_properties },
            { "d", "打开 Designer", function() qt.open_designer(file:match("%.ui$") and file or nil) end },
            { "u", "新建 .ui", qt.create_new_ui_interactive },
            { "c", "新建 Qt 类", qt.create_class_interactive },
            { "k", "绑定信号槽", "QtConnect" },
            { "S", "事件管理器", qt.show_events },
            { "j", "跳转到槽", qt.jump_to_slot },
            { "J", "定位控件", qt.locate_control },
            { "H", "查阅 Qt 文档", "QtDocs" },
            { "s", "查看配置", qt.show_current_config },
            { "g", "项目配置中心", "QtSettings" },
            { "R", "重新配置项目", qt.reconfigure_project },
            { "h", "快捷键帮助", qt.show_help },
            { "w", "动态控件与向导", "QtInsertWidget!" },
        },
        {
            { "A", "构建并运行", qt.quick_build_and_run },
            { "b", "构建项目", "QtBuild" },
            { "r", "运行项目", "QtRun" },
            { "x", "停止运行", "QtStop" },
            { "l", "查看输出", "QtOutput" },
            { "m", "切换构建模式", "QtSelectBuildMode" },
            { "o", "打开项目", "QtOpenProject" },
            { "p", "新建项目", "QtNewProject" },
            { "P", "快速创建项目", qt.new_project_quick },
            { "t", "选择 C++ 标准", qt.select_cxx_standard },
            { "1", "按 C++11 构建", standard("11") },
            { "4", "按 C++14 构建", standard("14") },
            { "7", "按 C++17 构建", standard("17") },
            { "2", "按 C++20 构建", standard("20") },
            { "M", "检查元类型", "QtCheckMetaTypes" },
            { "G", "配置指南", "QtGuide" },
        },
    }
    local width = math.max(12, math.min(60, vim.o.columns-4))
    local count = width >= 44 and 2 or 1
    local size = math.floor(width/count)
    local rows,keys = {},{}
    for col,items in ipairs(columns) do
        for i,item in ipairs(items) do
            local row = count==2 and i or (col-1)*#columns[1]+i
            rows[row]=rows[row] or {}
            rows[row][count==2 and col or 1]=item
            keys[item[1]]=item
        end
    end
    local buf = api.nvim_create_buf(false,true)
    vim.bo[buf].bufhidden="wipe"
    vim.bo[buf].filetype="qt_assistant_menu"
    vim.b[buf].snacks_scroll=false
    local lines={}
    for i,row in ipairs(rows) do
        local line=""
        for _,item in ipairs(row) do
            local label="  "..item[1].."   "..item[2]
            item.first=#line
            line=line..label..string.rep(" ",math.max(0,size-vim.fn.strdisplaywidth(label)))
            item.last=#line
        end
        lines[i]=line
    end
    api.nvim_buf_set_lines(buf,0,-1,false,lines)
    vim.bo[buf].modifiable=false
    local height=math.min(#rows,math.max(1,vim.o.lines-5))
    local name=vim.fs.basename(file)
    local title=" Qt 助手 "
    if name~="" and vim.fn.strdisplaywidth(name)+16<=width then title=title.."· "..name.." " end
    local win=api.nvim_open_win(buf,true,{
        relative="editor",style="minimal",border="rounded",
        width=width,height=height,col=math.max(0,math.floor((vim.o.columns-width-2)/2)),
        row=math.max(0,math.floor((vim.o.lines-height-3)/2)),
        title=title,title_pos="center",footer=" 方向键选择  ↵ 执行  q 关闭 ",
    })
    vim.wo[win].wrap=false
    vim.wo[win].scrolloff=0
    local ns=api.nvim_create_namespace("qt-assistant-menu")
    local row,col=1,1
    local function highlight()
        api.nvim_buf_clear_namespace(buf,ns,0,-1)
        for y,items in ipairs(rows) do
            for x,item in ipairs(items) do
                local active=y==row and x==col
                api.nvim_buf_set_extmark(buf,ns,y-1,item.first,{
                    end_col=active and item.last or item.first+3,
                    hl_group=active and "PmenuSel" or "Directory",
                })
            end
        end
        api.nvim_win_set_cursor(win,{row,rows[row][col].first+1})
    end
    local function close()
        if api.nvim_win_is_valid(win) then api.nvim_win_close(win,true) end
    end
    local function run(item)
        close()
        if type(item[3])=="string" then vim.cmd(item[3]) else item[3]() end
    end
    local function map(key,fn)
        vim.keymap.set("n",key,fn,{buffer=buf,silent=true,nowait=true})
    end
    for key,item in pairs(keys) do map(key,function() run(item) end) end
    map("<Up>",function() row=(row-2)%#rows+1;highlight() end)
    map("<Down>",function() row=row%#rows+1;highlight() end)
    local function swap() col=col%count+1;highlight() end
    map("<Left>",swap)
    map("<Right>",swap)
    map("<Tab>",swap)
    map("<CR>",function() run(rows[row][col]) end)
    map("<LeftMouse>",function()
        local mouse=vim.fn.getmousepos()
        if mouse.winid~=win or not rows[mouse.line] then return end
        local x=mouse.screencol-api.nvim_win_get_position(win)[2]-1
        local item=rows[mouse.line][math.floor((x-1)/size)+1]
        if item then run(item) end
    end)
    map("q",close)
    map("<Esc>",close)
    highlight()
end

-- 浮动窗口配置
local float_win_config = {
    relative = 'editor',
    width = 60,
    height = 20,
    col = math.floor((vim.o.columns - 60) / 2),
    row = math.floor((vim.o.lines - 20) / 2),
    style = 'minimal',
    border = 'rounded'
}

-- 显示类创建器界面
function M.show_class_creator()
    local class_types = {
        'main_window',
        'dialog', 
        'widget',
        'model',
        'delegate',
        'thread',
        'utility',
        'singleton'
    }
    
    -- 创建选择菜单内容
    local menu_items = {}
    table.insert(menu_items, "Qt Assistant - Class Creator")
    table.insert(menu_items, "=" .. string.rep("=", 40))
    table.insert(menu_items, "")
    
    for i, class_type in ipairs(class_types) do
        local class_info = get_class_type_info(class_type)
        if class_info then
            table.insert(menu_items, string.format("%d. %s", i, class_info.name))
            table.insert(menu_items, string.format("   %s", class_info.description))
            table.insert(menu_items, "")
        end
    end
    
    table.insert(menu_items, "Enter class type number (1-" .. #class_types .. "): ")
    
    -- 显示浮动窗口
    local buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, menu_items)
    
    local win = vim.api.nvim_open_win(buf, true, float_win_config)
    
    -- 设置窗口选项
    vim.api.nvim_win_set_option(win, 'cursorline', true)
    vim.api.nvim_win_set_option(win, 'number', false)
    vim.api.nvim_win_set_option(win, 'relativenumber', false)
    
    -- 设置键盘映射
    local function close_window()
        vim.api.nvim_win_close(win, true)
    end
    
    vim.api.nvim_buf_set_keymap(buf, 'n', 'q', '', {
        callback = close_window,
        noremap = true,
        silent = true
    })
    
    vim.api.nvim_buf_set_keymap(buf, 'n', '<Esc>', '', {
        callback = close_window,
        noremap = true,
        silent = true
    })
    
    -- 处理数字选择
    for i = 1, #class_types do
        vim.api.nvim_buf_set_keymap(buf, 'n', tostring(i), '', {
            callback = function()
                close_window()
                M.show_class_input(class_types[i])
            end,
            noremap = true,
            silent = true
        })
    end
end

-- 显示类名输入界面
function M.show_class_input(class_type)
    local class_info = get_class_type_info(class_type)
    
    -- 创建输入提示
    local prompt = string.format("Create %s\nEnter class name: ", class_info.name)
    
    vim.ui.input({prompt = prompt}, function(class_name)
        if class_name and class_name ~= "" then
            -- 显示选项配置界面
            M.show_options_config(class_name, class_type)
        end
    end)
end

-- 显示选项配置界面
function M.show_options_config(class_name, class_type)
    local class_info = get_class_type_info(class_type)
    
    local options_items = {}
    table.insert(options_items, "Class Configuration")
    table.insert(options_items, "=" .. string.rep("=", 30))
    table.insert(options_items, "")
    table.insert(options_items, "Class Name: " .. class_name)
    table.insert(options_items, "Class Type: " .. class_info.name)
    table.insert(options_items, "Base Class: " .. class_info.base_class)
    table.insert(options_items, "")
    table.insert(options_items, "Options:")
    
    local options = {
        generate_ui = class_info.files and vim.tbl_contains(class_info.files, "ui"),
        add_to_cmake = get_config().auto_update_cmake,
        generate_comments = get_config().generate_comments,
        target_subdir = nil,
        custom_dir = nil
    }
    
    local option_keys = {}
    local option_index = 1
    
    if options.generate_ui then
        table.insert(options_items, string.format("  %d. [x] Generate UI file", option_index))
        option_keys[option_index] = "generate_ui"
        option_index = option_index + 1
    end
    
    table.insert(options_items, string.format("  %d. [%s] Add to CMakeLists.txt", 
                                            option_index, options.add_to_cmake and "x" or " "))
    option_keys[option_index] = "add_to_cmake"
    option_index = option_index + 1
    
    table.insert(options_items, string.format("  %d. [%s] Generate comments", 
                                            option_index, options.generate_comments and "x" or " "))
    option_keys[option_index] = "generate_comments"
    option_index = option_index + 1

    table.insert(options_items, "  p. Target directory: " .. (options.custom_dir or "[default]") .. " (press p to change)")
    
    table.insert(options_items, "")
    table.insert(options_items, "Target subdir: (relative to include/src/ui) [default]")
    table.insert(options_items, "")
    table.insert(options_items, "Press number to toggle, 'd' to change subdir, 'c' to create, 'q' to quit")
    
    -- 创建浮动窗口
    local buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, options_items)
    
    local config = vim.tbl_extend('force', float_win_config, {height = #options_items + 2})
    local win = vim.api.nvim_open_win(buf, true, config)
    
    -- 设置窗口选项
    vim.api.nvim_win_set_option(win, 'cursorline', false)
    vim.api.nvim_win_set_option(win, 'number', false)
    vim.api.nvim_win_set_option(win, 'relativenumber', false)
    
    local function close_window()
        vim.api.nvim_win_close(win, true)
    end
    
    local function update_display()
        local new_items = {
            "Class Configuration",
            "=" .. string.rep("=", 30),
            "",
            "Class Name: " .. class_name,
            "Class Type: " .. class_info.name,
            "Base Class: " .. class_info.base_class,
            "",
            "Options:"
        }

        local new_option_index = 1
        if options.generate_ui then
            table.insert(new_items, string.format("  %d. [x] Generate UI file", new_option_index))
            new_option_index = new_option_index + 1
        end

        table.insert(new_items, string.format("  %d. [%s] Add to CMakeLists.txt", new_option_index, options.add_to_cmake and "x" or " "))
        new_option_index = new_option_index + 1

        table.insert(new_items, string.format("  %d. [%s] Generate comments", new_option_index, options.generate_comments and "x" or " "))

        table.insert(new_items, "")
        local subdir_line = options.target_subdir and options.target_subdir ~= '' and options.target_subdir or "[default]"
        table.insert(new_items, "Target subdir: (relative to include/src/ui) " .. subdir_line)
        table.insert(new_items, "")
        table.insert(new_items, "Press number to toggle, 'd' to change subdir, 'c' to create, 'q' to quit")

        vim.api.nvim_buf_set_lines(buf, 0, -1, false, new_items)
    end
    
    -- 设置键盘映射
    vim.api.nvim_buf_set_keymap(buf, 'n', 'q', '', {
        callback = close_window,
        noremap = true,
        silent = true
    })
    
    vim.api.nvim_buf_set_keymap(buf, 'n', '<Esc>', '', {
        callback = close_window,
        noremap = true,
        silent = true
    })
    
    -- 创建类
    vim.api.nvim_buf_set_keymap(buf, 'n', 'c', '', {
        callback = function()
            close_window()
            M.create_class_with_options(class_name, class_type, options)
        end,
        noremap = true,
        silent = true
    })
    
    -- 选项切换
    for i, key in pairs(option_keys) do
        vim.api.nvim_buf_set_keymap(buf, 'n', tostring(i), '', {
            callback = function()
                options[key] = not options[key]
                update_display()
            end,
            noremap = true,
            silent = true
        })
    end

    -- 自定义子目录
    vim.api.nvim_buf_set_keymap(buf, 'n', 'd', '', {
        callback = function()
            vim.ui.input({
                prompt = "Target subdir (relative to include/src/ui, empty for default): ",
                default = options.target_subdir or ""
            }, function(input)
                if input ~= nil then
                    options.target_subdir = input
                    update_display()
                end
            end)
        end,
        noremap = true,
        silent = true
    })

    -- 自定义目录（覆盖默认目录放置所有文件）
    vim.api.nvim_buf_set_keymap(buf, 'n', 'p', '', {
        callback = function()
            vim.ui.input({
                prompt = "Target directory (absolute or relative to cwd): ",
                default = options.custom_dir or "",
                completion = 'dir'
            }, function(input)
                if input ~= nil and input ~= '' then
                    options.custom_dir = vim.fs.normalize(input)
                else
                    options.custom_dir = nil
                end
                update_display()
            end)
        end,
        noremap = true,
        silent = true
    })

            update_display()
end

-- 使用选项创建类
function M.create_class_with_options(class_name, class_type, options)
    options = options or {}
    local root = require("qt-assistant.core.config").get().project_root
    local layout = require("qt-assistant.core.project_layout")
    if layout.backend(root) and not options.module then
        return layout.choose_module(root, function(module)
            if module then
                M.create_class_with_options(class_name, class_type, vim.tbl_extend("force", options, {
                    module = module, module_root = layout.target_dir(root, module),
                }))
            end
        end)
    end
    vim.notify("Creating " .. class_type .. " class: " .. class_name, vim.log.levels.INFO)
    
    -- 延迟加载core模块以避免循环依赖
    local ok, core = pcall(require, 'qt-assistant.core.class')
    if not ok then
        vim.notify('Error loading qt-assistant.core: ' .. tostring(core), vim.log.levels.ERROR)
        return
    end
    
    local success, error_msg = core.create_qt_class(class_name, class_type, options)
    
    if success then
        vim.notify("Class created successfully!", vim.log.levels.INFO)
        
        -- 询问是否打开创建的文件
        vim.ui.select({'Yes', 'No'}, {
            prompt = 'Open created files?'
        }, function(choice)
            if choice == 'Yes' then
                M.open_created_files(class_name, class_type, options)
            end
        end)
    else
        vim.notify("Error creating class: " .. (error_msg or "Unknown error"), vim.log.levels.ERROR)
    end
end

-- 打开创建的文件
function M.open_created_files(class_name, class_type, options)
    local file_manager = require('qt-assistant.core.file_manager')
    local system = require('qt-assistant.core.system')
    local target_dirs = file_manager.determine_target_directories(class_type, options)
    local filename = file_manager.class_name_to_filename(class_name)
    
    local files_to_open = {}
    
    -- 收集要打开的文件
    if target_dirs.header then
        local header_file = system.join_path(target_dirs.header, filename .. ".h")
        if file_manager.file_exists(header_file) then
            table.insert(files_to_open, header_file)
        end
    end
    
    if target_dirs.source then
        local source_file = system.join_path(target_dirs.source, filename .. ".cpp")
        if file_manager.file_exists(source_file) then
            table.insert(files_to_open, source_file)
        end
    end
    
    if target_dirs.ui then
        local ui_file = system.join_path(target_dirs.ui, filename .. ".ui")
        if file_manager.file_exists(ui_file) then
            table.insert(files_to_open, ui_file)
        end
    end
    
    -- 打开文件
    for _, file_path in ipairs(files_to_open) do
        vim.cmd("edit " .. vim.fn.fnameescape(file_path))
    end
    
    if #files_to_open > 0 then
        vim.notify("Opened " .. #files_to_open .. " files", vim.log.levels.INFO)
    end
end

-- 显示项目脚本管理器
function M.show_script_manager()
    local scripts = require('qt-assistant.core.scripts')
    local available_scripts = scripts.get_available_scripts()
    
    local menu_items = {}
    table.insert(menu_items, "Qt Assistant - Script Manager")
    table.insert(menu_items, "=" .. string.rep("=", 40))
    table.insert(menu_items, "")
    
    for i, script in ipairs(available_scripts) do
        table.insert(menu_items, string.format("%d. %s", i, script.display_name))
        table.insert(menu_items, string.format("   %s", script.description))
        table.insert(menu_items, "")
    end
    
    table.insert(menu_items, "Actions:")
    table.insert(menu_items, "s - Show script status")
    table.insert(menu_items, "i - Initialize scripts")
    table.insert(menu_items, "q - Quit")
    
    -- 创建浮动窗口
    local buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, menu_items)
    
    local config = vim.tbl_extend('force', float_win_config, {
        width = 70,
        height = math.min(#menu_items + 2, 25)
    })
    local win = vim.api.nvim_open_win(buf, true, config)
    
    -- 设置窗口选项
    vim.api.nvim_win_set_option(win, 'cursorline', true)
    vim.api.nvim_win_set_option(win, 'number', false)
    vim.api.nvim_win_set_option(win, 'relativenumber', false)
    
    local function close_window()
        vim.api.nvim_win_close(win, true)
    end
    
    -- 设置键盘映射
    vim.api.nvim_buf_set_keymap(buf, 'n', 'q', '', {
        callback = close_window,
        noremap = true,
        silent = true
    })
    
    vim.api.nvim_buf_set_keymap(buf, 'n', '<Esc>', '', {
        callback = close_window,
        noremap = true,
        silent = true
    })
    
    -- 显示脚本状态
    vim.api.nvim_buf_set_keymap(buf, 'n', 's', '', {
        callback = function()
            close_window()
            scripts.show_script_status()
        end,
        noremap = true,
        silent = true
    })
    
    -- 初始化脚本
    vim.api.nvim_buf_set_keymap(buf, 'n', 'i', '', {
        callback = function()
            close_window()
            scripts.init_scripts_directory()
            vim.notify("Scripts initialized!", vim.log.levels.INFO)
        end,
        noremap = true,
        silent = true
    })
    
    -- 运行脚本
    for i, script in ipairs(available_scripts) do
        vim.api.nvim_buf_set_keymap(buf, 'n', tostring(i), '', {
            callback = function()
                close_window()
                M.show_script_options(script.name)
            end,
            noremap = true,
            silent = true
        })
    end
end

-- 显示脚本选项
function M.show_script_options(script_name)
    local scripts = require('qt-assistant.core.scripts')
    
    vim.ui.select({'Run in background', 'Run in terminal', 'Edit script'}, {
        prompt = 'Choose action for ' .. script_name .. ':'
    }, function(choice)
        if choice == 'Run in background' then
            scripts.run_script(script_name, {in_terminal = false})
        elseif choice == 'Run in terminal' then
            scripts.run_script(script_name, {in_terminal = true})
        elseif choice == 'Edit script' then
            scripts.edit_script(script_name)
        end
    end)
end

-- 显示项目管理界面
function M.show_project_manager()
    local project_manager = require('qt-assistant.core.project_manager')
    local current_project = project_manager.get_current_project()
    
    local menu_items = {}
    table.insert(menu_items, "Qt Assistant - Project Manager")
    table.insert(menu_items, "=" .. string.rep("=", 40))
    table.insert(menu_items, "")
    
    if current_project then
        table.insert(menu_items, "Current Project: " .. current_project.path)
        table.insert(menu_items, "Project Type: " .. current_project.type)
        table.insert(menu_items, "")
    else
        table.insert(menu_items, "No project currently loaded")
        table.insert(menu_items, "")
    end
    
    table.insert(menu_items, "Actions:")
    table.insert(menu_items, "1. Open project (interactive)")
    table.insert(menu_items, "2. Create new project")
    table.insert(menu_items, "3. Show project templates")
    table.insert(menu_items, "4. Build project")
    table.insert(menu_items, "5. Run project")
    table.insert(menu_items, "6. Clean project")
    table.insert(menu_items, "m. Open project by path")
    table.insert(menu_items, "")
    table.insert(menu_items, "Press number/letter to select, 'q' to quit")
    
    -- 创建浮动窗口
    local buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, menu_items)
    
    local config = vim.tbl_extend('force', float_win_config, {
        width = 70,
        height = math.min(#menu_items + 2, 20)
    })
    local win = vim.api.nvim_open_win(buf, true, config)
    
    -- 设置窗口选项
    vim.api.nvim_win_set_option(win, 'cursorline', true)
    vim.api.nvim_win_set_option(win, 'number', false)
    vim.api.nvim_win_set_option(win, 'relativenumber', false)
    
    local function close_window()
        vim.api.nvim_win_close(win, true)
    end
    
    -- 设置键盘映射
    vim.api.nvim_buf_set_keymap(buf, 'n', 'q', '', {
        callback = close_window,
        noremap = true,
        silent = true
    })
    
    vim.api.nvim_buf_set_keymap(buf, 'n', '<Esc>', '', {
        callback = close_window,
        noremap = true,
        silent = true
    })
    
    -- 功能选择
    local actions = {
        ['1'] = function()
            close_window()
            require('qt-assistant').open_project_interactive()
        end,
        ['2'] = function()
            close_window()
            vim.ui.input({prompt = 'Project name: '}, function(name)
                if name then
                    local templates = {
                        'widget_app',
                        'quick_app',
                        'console_app',
                        'static_lib',
                        'shared_lib',
                        'plugin'
                    }
                    vim.ui.select(templates, {
                        prompt = 'Select template:'
                    }, function(template)
                        if template then
                            project_manager.new_project(name, template)
                        end
                    end)
                end
            end)
        end,
        ['3'] = function()
            close_window()
            project_manager.list_templates()
        end,
        ['4'] = function()
            close_window()
            local build_manager = require('qt-assistant.core.build_manager')
            build_manager.build_project()
        end,
        ['5'] = function()
            close_window()
            local build_manager = require('qt-assistant.core.build_manager')
            build_manager.run_project()
        end,
        ['6'] = function()
            close_window()
            local build_manager = require('qt-assistant.core.build_manager')
            build_manager.clean_project()
        end,
        ['m'] = function()
            close_window()
            vim.ui.input({prompt = 'Project path: ', default = vim.fn.getcwd(), completion = 'dir'}, function(path)
                if path then
                    project_manager.open_project(path)
                end
            end)
        end
    }
    
    for key, action in pairs(actions) do
        vim.api.nvim_buf_set_keymap(buf, 'n', key, '', {
            callback = action,
            noremap = true,
            silent = true
        })
    end
end

-- 显示UI设计师管理界面
function M.show_designer_manager()
    local designer = require('qt-assistant.core.designer')
    local ui_files = designer.find_ui_files()
    local editor_status = designer.get_editor_status()
    
    local menu_items = {}
    table.insert(menu_items, "Qt Assistant - UI Designer Manager")
    table.insert(menu_items, "=" .. string.rep("=", 50))
    table.insert(menu_items, "")
    
    -- 显示可用编辑器状态
    table.insert(menu_items, "Available Editors:")
    for editor_type, status in pairs(editor_status) do
        local status_text = status.available and "AVAILABLE" or "NOT FOUND"
        table.insert(menu_items, string.format("  • %s: %s", status.name, status_text))
    end
    table.insert(menu_items, "")
    
    -- 显示UI文件
    if #ui_files > 0 then
        table.insert(menu_items, "UI Files in Project:")
        for i, ui_info in ipairs(ui_files) do
            table.insert(menu_items, string.format("  %d. %s (%s)", i, ui_info.relative_path, ui_info.class_name))
        end
        table.insert(menu_items, "")
    else
        table.insert(menu_items, "No UI files found in project")
        table.insert(menu_items, "")
    end
    
    table.insert(menu_items, "Actions:")
    table.insert(menu_items, "d - Open Designer with current file")
    table.insert(menu_items, "p - Preview current UI file")
    table.insert(menu_items, "s - Sync UI files")
    table.insert(menu_items, "1-9 - Open specific UI file")
    table.insert(menu_items, "q - Quit")
    
    -- 创建浮动窗口
    local buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, menu_items)
    
    local config = vim.tbl_extend('force', float_win_config, {
        width = 80,
        height = math.min(#menu_items + 2, 25)
    })
    local win = vim.api.nvim_open_win(buf, true, config)
    
    -- 设置窗口选项
    vim.api.nvim_win_set_option(win, 'cursorline', false)
    vim.api.nvim_win_set_option(win, 'number', false)
    vim.api.nvim_win_set_option(win, 'relativenumber', false)
    
    local function close_window()
        vim.api.nvim_win_close(win, true)
    end
    
    -- 设置键盘映射
    vim.api.nvim_buf_set_keymap(buf, 'n', 'q', '', {
        callback = close_window,
        noremap = true,
        silent = true
    })
    
    vim.api.nvim_buf_set_keymap(buf, 'n', '<Esc>', '', {
        callback = close_window,
        noremap = true,
        silent = true
    })
    
    vim.api.nvim_buf_set_keymap(buf, 'n', 'd', '', {
        callback = function()
            close_window()
            designer.open_designer_current()
        end,
        noremap = true,
        silent = true
    })
    
    vim.api.nvim_buf_set_keymap(buf, 'n', 'p', '', {
        callback = function()
            close_window()
            designer.preview_ui()
        end,
        noremap = true,
        silent = true
    })
    
    vim.api.nvim_buf_set_keymap(buf, 'n', 's', '', {
        callback = function()
            close_window()
            designer.sync_ui()
        end,
        noremap = true,
        silent = true
    })
    
    -- UI文件快速打开
    for i = 1, math.min(#ui_files, 9) do
        vim.api.nvim_buf_set_keymap(buf, 'n', tostring(i), '', {
            callback = function()
                close_window()
                designer.open_designer(ui_files[i].path)
            end,
            noremap = true,
            silent = true
        })
    end
end

-- 显示构建状态管理界面
function M.show_build_manager()
    local build_manager = require('qt-assistant.core.build_manager')
    build_manager.show_build_status()
end

-- 显示插件帮助信息
function M.show_info_window(info_lines)
    if #vim.api.nvim_list_uis() == 0 then
        vim.notify(table.concat(info_lines or {}, '\n'), vim.log.levels.INFO)
        return
    end
    local buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, info_lines)
    
    local config = vim.tbl_extend('force', float_win_config, {
        width = 80,
        height = math.min(#info_lines + 2, 30)
    })
    local win = vim.api.nvim_open_win(buf, true, config)
    
    vim.api.nvim_win_set_option(win, 'number', false)
    vim.api.nvim_win_set_option(win, 'relativenumber', false)
    vim.api.nvim_buf_set_option(buf, 'modifiable', false)
    
    local function close_window()
        vim.api.nvim_win_close(win, true)
    end
    
    vim.api.nvim_buf_set_keymap(buf, 'n', 'q', '', {
        callback = close_window,
        noremap = true,
        silent = true
    })
    vim.api.nvim_buf_set_keymap(buf, 'n', '<Esc>', '', {
        callback = close_window,
        noremap = true,
        silent = true
    })
end

function M.show_help()
    local help_items = {
        "Qt Assistant Plugin - Help",
        string.rep("=", 40),
        "",
        "Commands:",
        "  :QtCreateClass <name> <type>  - Create Qt class",
        "  :QtNewUi <name>               - Create UI file",
        "  :QtAssistant                  - Interactive interface",
        "  :QtScripts                    - Project script manager",
        "",
        "Project Management:",
        "  :QtOpenProject [path]         - Open Qt project",
        "  :QtNewProject <name> <type>   - Create new project",
        "  :QtBuild                      - Build project (CMake, qmake, or xmake)",
        "  :QtRun                        - Run project",
        "  :QtClean                      - Clean project",
        "",
        "UI Designer:",
        "  :QtDesigner [file]            - Open Qt Designer",
        "  :QtEditUi [file]              - Edit an existing UI file",
        "  Designer manager: d/p/s       - Open current, preview, or sync UI",
        "",
        "Supported Class Types:",
        "  main_window  - Main window class",
        "  dialog       - Dialog class",
        "  widget       - Custom widget class",
        "  model        - Data model class",
        "  delegate     - Item delegate class",
        "  thread       - Thread class",
        "  utility      - Utility class",
        "  singleton    - Singleton class",
        "",
        "Available Scripts:",
        "  build        - Build project",
        "  clean        - Clean build files",
        "  run          - Run application",
        "  debug        - Debug application",
        "  test         - Run tests",
        "",
        "Project Templates:",
        "  widget_app   - Qt Widgets Application",
        "  quick_app    - Qt Quick Application", 
        "  console_app  - Qt Console Application",
        "  library      - Qt Library",
        "",
        "Configuration:",
        "  The plugin can be configured in your init.lua:",
        "  require('qt-assistant').setup({",
        "    project_root = vim.fn.getcwd(),",
        "    naming_convention = 'snake_case',",
        "    auto_update_cmake = true",
        "  })",
        "",
        "Press 'q' or <Esc> to close this help"
    }
    
    local buf = vim.api.nvim_create_buf(false, true)
    vim.api.nvim_buf_set_lines(buf, 0, -1, false, help_items)
    
    local config = vim.tbl_extend('force', float_win_config, {
        width = 80,
        height = math.min(#help_items + 2, 30)
    })
    local win = vim.api.nvim_open_win(buf, true, config)
    
    vim.api.nvim_win_set_option(win, 'number', false)
    vim.api.nvim_win_set_option(win, 'relativenumber', false)
    vim.api.nvim_buf_set_option(buf, 'modifiable', false)
    
    local function close_window()
        vim.api.nvim_win_close(win, true)
    end
    
    vim.api.nvim_buf_set_keymap(buf, 'n', 'q', '', {
        callback = close_window,
        noremap = true,
        silent = true
    })
    
    vim.api.nvim_buf_set_keymap(buf, 'n', '<Esc>', '', {
        callback = close_window,
        noremap = true,
        silent = true
    })
end

return M
