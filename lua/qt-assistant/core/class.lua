-- Qt Assistant Plugin - Core functionality module
-- 核心功能模块

local M = {}
local file_manager = require('qt-assistant.core.file_manager')
local templates = require('qt-assistant.core.templates')
local cmake = require('qt-assistant.core.cmake')

-- Restrict generated identifiers to valid, non-reserved C++ class names.
local reserved = {}
for _, word in ipairs(vim.split(
    "alignas alignof and and_eq asm auto bitand bitor bool break case catch char char8_t char16_t char32_t class compl concept const consteval constexpr constinit const_cast continue co_await co_return co_yield decltype default delete do double dynamic_cast else enum explicit export extern false float for friend goto if inline int long mutable namespace new noexcept not not_eq nullptr operator or or_eq private protected public register reinterpret_cast requires return short signed sizeof static static_assert static_cast struct switch template this thread_local throw true try typedef typeid typename union unsigned using virtual void volatile wchar_t while xor xor_eq",
    " ", { plain = true })) do reserved[word] = true end

function M.validate_class_name(class_name)
    return type(class_name) == "string" and class_name:match("^[A-Za-z][A-Za-z0-9_]*$") ~= nil
        and not class_name:find("__", 1, true) and not reserved[class_name]
end

-- Main function to create Qt class
function M.create_qt_class(class_name, class_type, options)
    if not M.validate_class_name(class_name) then return false, "无效或保留的 C++ 类名。" end
    options = options or {}
    local config = require('qt-assistant.core.config').get()
    local root = config.project_root
    local layout = require("qt-assistant.core.project_layout")
    local backend = layout.backend(root)
    local active = require("qt-assistant.core.build_manager").detect_build_system(root)
    if backend then
        if active ~= backend then return false, "请切回模块布局对应的构建系统。" end
        local modules = layout.modules(root)
        local module = options.module or (#modules == 1 and modules[1])
        if not module or not vim.tbl_contains(modules, module) then
            return false, "请先选择有效的所属模块。"
        end
        options = vim.tbl_extend("force", options, { module = module, module_root = layout.target_dir(root, module) })
        if options.custom_dir and not vim.fs.relpath(options.module_root, options.custom_dir) then
            return false, "生成目录必须位于选中的模块内。"
        end
    end
    
    -- Get template configuration
    local template_config = templates.get_template_config(class_type)
    if not template_config then
        return false, "Unknown class type: " .. class_type
    end
    
    local system = require('qt-assistant.core.system')
    local target_dirs = file_manager.determine_target_directories(class_type, options)
    
    -- Generate file content
    local files = M.generate_class_files(class_name, class_type, template_config, options)
    for _, file in pairs(files) do
        if not file.content or file.content == "" then return false, "缺少生成模板：" .. file.name end
    end
    
    for file_type, file_info in pairs(files) do
        local target_dir = target_dirs[file_type]
        if target_dir then
            file_info.full_path = system.join_path(target_dir, file_info.name)
        end
    end

    -- Create files
    local success, error_msg = file_manager.create_files(files, target_dirs)
    if not success then
        return false, error_msg
    end
    
    if options.ui_file then
        files.ui = { full_path = vim.fn.fnamemodify(options.ui_file, ":p") }
    end

    -- Update CMakeLists.txt if enabled
    if backend then
        if not layout.add_sources(root, options.module, files) then
            return false, "源码已生成，但无法更新模块构建文件。"
        end
    elseif config.auto_update_cmake and active == "cmake" then
        if not cmake.add_source_files(files) then return false, "源码已生成，但未能登记到 CMake。" end
    end
    
    return true
end

-- Generate class file content
function M.generate_class_files(class_name, class_type, template_config, options)
    local files = {}
    
    -- Template variables
    local template_vars = {
        CLASS_NAME = class_name,
        CLASS_NAME_UPPER = string.upper(class_name),
        CLASS_NAME_LOWER = string.lower(class_name),
        FILE_NAME = file_manager.class_name_to_filename(class_name),
        HEADER_GUARD = M.generate_header_guard(class_name),
        DATE = os.date('%Y-%m-%d'),
        YEAR = os.date('%Y'),
        UI_CLASS_NAME = options.ui_class_name or class_name,
        UI_HEADER = "ui_" .. (options.ui_file and vim.fn.fnamemodify(options.ui_file, ":t:r")
            or file_manager.class_name_to_filename(class_name)) .. ".h",
        HAS_UI_FILE = options.ui_file ~= nil or template_config.has_ui,
        INCLUDE_UI = options.include_ui or false
    }
    
    -- Generate header file
    if template_config.has_header then
        local header_content = templates.render_template(class_type .. '_header', template_vars)
        files.header = {
            name = template_vars.FILE_NAME .. '.h',
            content = header_content,
            type = 'header'
        }
    end
    
    -- Generate source file
    if template_config.has_source then
        local source_content = templates.render_template(class_type .. '_source', template_vars)
        files.source = {
            name = template_vars.FILE_NAME .. '.cpp',
            content = source_content,
            type = 'source'
        }
    end
    
    -- Generate UI file (if not from existing UI)
    if template_config.has_ui and not options.ui_file then
        local ui_content = templates.render_template(class_type .. '_ui', template_vars)
        files.ui = {
            name = template_vars.FILE_NAME .. '.ui',
            content = ui_content,
            type = 'ui'
        }
    end
    
    return files
end

-- Generate header file guard macro
function M.generate_header_guard(class_name)
    local filename = file_manager.class_name_to_filename(class_name)
    return string.upper(filename) .. "_H"
end

-- Get supported class types
function M.get_supported_class_types()
    return {'main_window', 'dialog', 'widget', 'model', 'delegate', 'thread', 'utility', 'singleton', 'plain', 'header'}
end

return M
