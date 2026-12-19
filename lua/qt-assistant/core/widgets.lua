-- Qt Assistant - 控件插入向导与控件管理器（对齐 wpf-assistant lua/wpf-assistant/widgets.lua）
-- 功能：
--   1. 五步插入向导：类型 → 属性 → 父容器/布局 → 信号槽 → 预览确认（:QtInsertWidget / <leader>Qi）；
--      生成方式二选一：改 .ui 文件，或直接生成 C++ 控件代码（new + addWidget）。
--   2. 控件管理器：层级树、定位、属性、重命名（同步 ui-> 引用）、移动、复制、删除、检查（:QtWidgets / <leader>QI）。
--   3. 属性编辑：:QtWidgetProperties / <leader>Qv（.ui 文件）。
-- 所有编辑仅作用于缓冲区（可撤销，不强行写盘）。

local M = {}
local api = vim.api

local function warn(s) vim.notify("QtWidgets: " .. s, vim.log.levels.WARN) end
local function info(s) vim.notify("QtWidgets: " .. s, vim.log.levels.INFO) end

local function read(path)
    if not path then return "" end
    local b = vim.fn.bufnr(path)
    if b >= 0 and api.nvim_buf_is_loaded(b) then
        return table.concat(api.nvim_buf_get_lines(b, 0, -1, false), "\n")
    end
    if vim.fn.filereadable(path) == 1 then
        return table.concat(vim.fn.readfile(path), "\n")
    end
    return ""
end

local function editable(path)
    local b = vim.fn.bufadd(path)
    vim.fn.bufload(b)
    if not vim.bo[b].modifiable or vim.bo[b].readonly then
        warn("文件只读 " .. path)
        return nil
    end
    return b
end

-- ==================== 控件目录 ====================

local CATALOG = {
    { kind = "QPushButton", label = "按钮", text = true },
    { kind = "QLabel", label = "标签", text = true },
    { kind = "QLineEdit", label = "单行输入", text = true },
    { kind = "QTextEdit", label = "多行输入" },
    { kind = "QPlainTextEdit", label = "纯文本输入" },
    { kind = "QCheckBox", label = "复选框", text = true },
    { kind = "QRadioButton", label = "单选框", text = true },
    { kind = "QComboBox", label = "下拉框" },
    { kind = "QListWidget", label = "列表" },
    { kind = "QTableWidget", label = "表格" },
    { kind = "QTreeWidget", label = "树形控件" },
    { kind = "QProgressBar", label = "进度条" },
    { kind = "QSlider", label = "滑块" },
    { kind = "QSpinBox", label = "数字输入" },
    { kind = "QDateEdit", label = "日期选择" },
    { kind = "QGroupBox", label = "分组框", text = true },
}

local LAYOUTS = {
    { kind = "QVBoxLayout", label = "垂直布局" },
    { kind = "QHBoxLayout", label = "水平布局" },
    { kind = "QGridLayout", label = "网格布局" },
    { kind = "QFormLayout", label = "表单布局" },
    { kind = "QSplitter", label = "分割器" },
    { kind = "QScrollArea", label = "滚动区域" },
    { kind = "QTabWidget", label = "选项卡" },
    { kind = "QFrame", label = "边框容器" },
    { kind = "QWidget", label = "通用容器" },
}

local layout_types = { QVBoxLayout = true, QHBoxLayout = true, QGridLayout = true, QFormLayout = true }
local containers = { QWidget = true, QDialog = true, QMainWindow = true, QFrame = true,
    QGroupBox = true, QSplitter = true, QScrollArea = true, QTabWidget = true }
local text_setters = { QPushButton = "setText", QLabel = "setText", QLineEdit = "setText",
    QCheckBox = "setText", QRadioButton = "setText", QGroupBox = "setTitle" }
local builtin = {}
for _, entry in ipairs(CATALOG) do builtin[entry.kind] = true end
for _, entry in ipairs(LAYOUTS) do builtin[entry.kind] = true end

local function xml_escape(value)
    return (tostring(value):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"))
end

local function xml_unescape(value)
    local entities = { amp = "&", lt = "<", gt = ">", quot = '"', apos = "'" }
    return (value:gsub("&([%a]+);", function(key) return entities[key] end))
end

local function cpp_escape(value)
    return (tostring(value):gsub('[\"\\%c]', function(c)
        if c == '\n' then return "\\n" end
        if c == '\r' then return "\\r" end
        if c == '\t' then return "\\t" end
        if c == '"' or c == '\\' then return '\\' .. c end
        return ("\\%03o"):format(c:byte())
    end))
end

local function dimension(value)
    local n = tonumber(value)
    if n and n > 0 and n <= 16777215 and n == math.floor(n) then return n end
end

local function coordinate(value)
    local n = tonumber(value) or 0
    return math.max(0, math.min(9999, math.floor(n)))
end

-- ==================== .ui 树解析 ====================

--- 收集 .ui 的 widget/layout 元素树（行号与原文对齐；<item> 包装透明处理）
--- @param xml string
--- @return table[]
function M.collect_tree(xml)
    local clean = (xml or ""):gsub("<!%-%-.-%-%->", function(c) return (c:gsub("[^\n]", " ")) end)
    local items, stack = {}, {}
    local line_starts = { 1 }
    local pos = 1
    while true do
        local nl = clean:find("\n", pos, true)
        if not nl then break end
        line_starts[#line_starts + 1] = nl + 1
        pos = nl + 1
    end
    local function line_of(offset)
        local lo, hi = 1, #line_starts
        while lo < hi do
            local mid = math.floor((lo + hi + 1) / 2)
            if line_starts[mid] <= offset then lo = mid else hi = mid - 1 end
        end
        return lo
    end

    local i, len = 1, #clean
    while i <= len do
        local lt = clean:find("<", i, true)
        if not lt then break end
        local ch = clean:sub(lt + 1, lt + 1)
        local row = line_of(lt)
        if ch == "/" then
            local kind = clean:match("^</%s*([%w_]+)", lt)
            if kind == "widget" or kind == "layout" then
                local top = stack[#stack]
                if top then
                    items[top].end_line = row
                    table.remove(stack)
                end
            end
            local gt = clean:find(">", lt + 1, true)
            i = gt and (gt + 1) or (len + 1)
        elseif ch == "?" or ch == "!" then
            local gt = clean:find(">", lt + 1, true)
            i = gt and (gt + 1) or (len + 1)
        else
            local tag = clean:match("^<([%w_]+)", lt)
            local gt = clean:find(">", lt + 1, true)
            if tag == "widget" or tag == "layout" then
                local attrs = clean:match("^<[%w_]+([^>]*)", lt) or ""
                local class = attrs:match('class%s*=%s*"([^"]*)"')
                local name = attrs:match('name%s*=%s*"([^"]*)"')
                local path_parts = {}
                for _, idx in ipairs(stack) do
                    local ancestor = items[idx]
                    path_parts[#path_parts + 1] = ancestor and (ancestor.name or ancestor.kind) or "?"
                end
                local display = name or class or tag
                path_parts[#path_parts + 1] = display
                items[#items + 1] = {
                    element = tag,
                    kind = class or tag,
                    name = name,
                    depth = #stack,
                    path = table.concat(path_parts, " └ "),
                    start_line = row,
                    container = tag == "layout" or containers[class] or #stack == 0,
                }
                if attrs:match("/%s*$") then
                    items[#items].self_closing = true
                    items[#items].end_line = row
                else
                    table.insert(stack, #items)
                end
            elseif tag == "item" then
                -- grid/form 的包装元素：透明处理，不进栈
            elseif tag == "spacer" then
                -- 占位控件：目录中收录
                local path_parts = {}
                for _, idx in ipairs(stack) do
                    local ancestor = items[idx]
                    path_parts[#path_parts + 1] = ancestor and (ancestor.name or ancestor.kind) or "?"
                end
                items[#items + 1] = {
                    element = "widget", kind = "QSpacerItem", name = nil, depth = #stack,
                    path = table.concat(path_parts, " └ ") .. " └ spacer",
                    start_line = row, end_line = row, container = false, spacer = true,
                }
            end
            i = gt and (gt + 1) or (len + 1)
        end
    end
    -- 兜底：未闭合元素（残缺 .ui）
    for _, item in ipairs(items) do
        if not item.end_line then item.end_line = item.start_line end
    end
    return items
end

--- 定位 .ui 中某元素的真实块范围（grid/form 的 <item> 包装也算进去）
local function block_range(lines, item)
    local start_line, end_line = item.start_line, item.end_line or item.start_line
    if not item.spacer then
        local above = lines[start_line - 1] or ""
        if above:match("^%s*<item[%s>]") then start_line = start_line - 1 end
        local below = lines[end_line + 1] or ""
        if start_line < item.start_line and below:match("^%s*</item>%s*$") then end_line = end_line + 1 end
    end
    return start_line, end_line
end

--- 解析 .ui 某控件块内的属性表 { name = value }（string/bool/number）
local function parse_properties(lines, start_line, end_line)
    local props, order = {}, {}
    for l = start_line, end_line do
        local name = (lines[l] or ""):match('<property%s+name%s*=%s*"([^"]+)"')
        if name and not props[name] then
            local value = (lines[l] or ""):match("<string>(.*)</string>")
            local width, height
            for m = l + 1, math.min(end_line, l + 6) do
                if value then break end
                local inner = lines[m] or ""
                value = inner:match("<string>(.*)</string>")
                    or inner:match("<bool>(%w+)</bool>")
                    or inner:match("<number>(%-?%d+)</number>")
                if value then break end
                width = width or inner:match("<width>(%d+)</width>")
                height = height or inner:match("<height>(%d+)</height>")
                if width and height then
                    value = width .. "x" .. height
                    break
                end
            end
            props[name] = xml_unescape(value or "")
            order[#order + 1] = name
        end
    end
    return props, order
end

--- 展开控件树：管理器列表条目（控件 + 布局 + 属性摘要）
function M.catalog(ctx)
    local tree = {}
    if ctx.xml and ctx.xml ~= "" then
        local lines = vim.split(ctx.xml, "\n", { plain = true })
        for _, item in ipairs(M.collect_tree(ctx.xml)) do
            item.props = parse_properties(lines, item.start_line, item.end_line or item.start_line)
            tree[#tree + 1] = item
        end
        return tree
    end
    -- 无 .ui：退化为 C++ new 控件的平铺列表
    local ok, connections = pcall(require, "qt-assistant.core.connections")
    if ok and connections.session then
        local _, items = connections.session(vim.fs.normalize(api.nvim_buf_get_name(0)))
        for _, item in ipairs(items or {}) do
            tree[#tree + 1] = {
                element = "cpp", kind = item.class, name = item.name, path = item.expr,
                depth = 0, start_line = item.row, end_line = item.row,
                container = false, cpp_expr = item.expr,
            }
        end
    end
    return tree
end

-- ==================== 代码生成 ====================

--- .ui 模式：生成控件 XML 块
local function build_ui_lines(kind, props, parent, row, col)
    local lines = {}
    local in_layout = parent and parent.element == "layout"
    local grid_form = in_layout and (parent.kind == "QGridLayout" or parent.kind == "QFormLayout")
    local tag = layout_types[kind] and "layout" or "widget"
    if grid_form then
        lines[#lines + 1] = ('<item row="%d" column="%d">'):format(coordinate(row), coordinate(col))
    elseif in_layout then
        lines[#lines + 1] = "<item>"
    end
    lines[#lines + 1] = ('<%s class="%s" name="%s">'):format(tag, kind, props.name)
    if tag == "layout" then
        lines[#lines + 1] = "</layout>"
        if in_layout then lines[#lines + 1] = "</item>" end
        return lines
    end
    if props.text and props.text ~= "" and text_setters[kind] then
        lines[#lines + 1] = (' <property name="%s">'):format(kind == "QGroupBox" and "title" or "text")
        lines[#lines + 1] = '  <string>' .. xml_escape(props.text) .. '</string>'
        lines[#lines + 1] = ' </property>'
    end
    if parent and parent.kind == "QTabWidget" then
        lines[#lines + 1] = ' <attribute name="title"><string>' .. xml_escape(props.name) .. '</string></attribute>'
    end
    if props.tooltip and props.tooltip ~= "" then
        lines[#lines + 1] = ' <property name="toolTip">'
        lines[#lines + 1] = '  <string>' .. xml_escape(props.tooltip) .. '</string>'
        lines[#lines + 1] = ' </property>'
    end
    local width, height = dimension(props.width), dimension(props.height)
    if width and height then
        lines[#lines + 1] = ' <property name="minimumSize">'
        lines[#lines + 1] = '  <size>'
        lines[#lines + 1] = '   <width>' .. width .. '</width>'
        lines[#lines + 1] = '   <height>' .. height .. '</height>'
        lines[#lines + 1] = '  </size>'
        lines[#lines + 1] = ' </property>'
    end
    if props.enabled == false then
        lines[#lines + 1] = ' <property name="enabled">'
        lines[#lines + 1] = '  <bool>false</bool>'
        lines[#lines + 1] = ' </property>'
    end
    if props.visible == false then
        lines[#lines + 1] = ' <property name="visible">'
        lines[#lines + 1] = '  <bool>false</bool>'
        lines[#lines + 1] = ' </property>'
    end
    lines[#lines + 1] = '</widget>'
    if in_layout then
        lines[#lines + 1] = '</item>'
    end
    return lines
end

--- C++ 模式：生成 new + 属性设置 + addWidget 代码行
local function build_cpp_lines(kind, props, parent_expr, parent_kind, row, col)
    local var, is_layout = props.name, layout_types[kind]
    local layout_parent = layout_types[parent_kind]
    local ctor = layout_parent and (is_layout and "" or "this")
        or ((parent_kind == "QSplitter" or parent_kind == "QScrollArea" or parent_kind == "QTabWidget"
            or parent_kind == "QMainWindow") and "this" or parent_expr)
    local lines = {
        ("auto *%s = new %s(%s);"):format(var, kind, ctor),
        ('%s->setObjectName("%s");'):format(var, var),
    }
    local width, height = dimension(props.width), dimension(props.height)
    if not is_layout then
        if text_setters[kind] and props.text and props.text ~= "" then
            lines[#lines + 1] = ('%s->%s(tr("%s"));'):format(var, text_setters[kind], cpp_escape(props.text))
        end
        if width and height then lines[#lines + 1] = ('%s->setFixedSize(%d, %d);'):format(var, width, height) end
        if props.tooltip and props.tooltip ~= "" then
            lines[#lines + 1] = ('%s->setToolTip(tr("%s"));'):format(var, cpp_escape(props.tooltip))
        end
        if props.enabled == false then lines[#lines + 1] = ('%s->setEnabled(false);'):format(var) end
        if props.visible == false then lines[#lines + 1] = ('%s->setVisible(false);'):format(var) end
    end
    if parent_kind == "QGridLayout" then
        lines[#lines + 1] = ("%s->%s(%s, %d, %d);"):format(parent_expr, is_layout and "addLayout" or "addWidget",
            var, coordinate(row), coordinate(col))
    elseif parent_kind == "QFormLayout" then
        local role = coordinate(col) == 0 and "LabelRole" or "FieldRole"
        lines[#lines + 1] = ("%s->%s(%d, QFormLayout::%s, %s);"):format(parent_expr,
            is_layout and "setLayout" or "setWidget", coordinate(row), role, var)
    elseif layout_parent or not parent_kind or parent_kind == "QSplitter" then
        lines[#lines + 1] = ('%s->%s(%s);'):format(parent_expr, is_layout and "addLayout" or "addWidget", var)
    elseif parent_kind == "QScrollArea" or parent_kind == "QMainWindow" then
        lines[#lines + 1] = ('%s->%s(%s);'):format(parent_expr,
            parent_kind == "QScrollArea" and "setWidget" or "setCentralWidget", var)
    elseif parent_kind == "QTabWidget" then
        lines[#lines + 1] = ('%s->addTab(%s, tr("%s"));'):format(parent_expr, var, var)
    end
    return lines, var
end

-- ==================== 五步向导 ====================

local choose_props, choose_parent, choose_binding, confirm_and_apply

local function identifier_ok(name)
    return type(name) == "string" and name:match("^[%a_][%w_]*$") ~= nil
end

--- 自定义控件：.ui customwidget 提示 + cpp new 的自定义类
local function custom_kinds(ctx)
    local seen, out = {}, {}
    for cls in (ctx.xml or ""):gmatch("<customwidget>%s*<class>([^<]+)</class>") do
        if not seen[cls] then
            seen[cls] = true
            out[#out + 1] = { kind = cls, label = "自定义控件 · " .. cls }
        end
    end
    return out
end

--- 步骤 1：生成方式与控件类型
local function choose_kind(ctx, state, back)
    local options = {}
    for _, entry in ipairs(CATALOG) do
        options[#options + 1] = { kind = entry.kind, text = entry.text,
            label = ("%s          %s"):format(entry.kind, entry.label) }
    end
    for _, entry in ipairs(LAYOUTS) do
        options[#options + 1] = { kind = entry.kind, label = ("布局容器 · %s  %s"):format(entry.kind, entry.label) }
    end
    for _, entry in ipairs(custom_kinds(ctx)) do
        options[#options + 1] = entry
    end
    options[#options + 1] = { manual = true, label = "搜索更多控件…" }
    if back then
        options[#options + 1] = { back = true, label = "← 返回上一步" }
    end

    local function pick_kind(sel)
        state.kind = sel.kind
        state.text = state.text or ""
        choose_props(ctx, state, function()
            choose_kind(ctx, state, back)
        end)
    end

    vim.ui.select(options, { prompt = "1/5 添加控件 · 选择控件类型", format_item = function(o) return o.label end },
    function(sel)
        if not sel then return end
        if sel.back then return back and back() end
        if sel.manual then
            vim.ui.input({ prompt = "1/5 输入控件类名（如 QToolButton、MyButton）：" }, function(kind)
                kind = vim.trim(kind or "")
                if not kind:match("^[%a_][%w_]*$") then return warn("请输入有效的 C++ 控件类名") end
                pick_kind({ kind = kind })
            end)
            return
        end
        pick_kind(sel)
    end)
end

--- 步骤 2：控件属性
function choose_props(ctx, state, back)
    vim.ui.select({ "逐项输入属性", "返回上一步" }, { prompt = "2/5 控件属性（" .. state.kind .. "）" },
    function(choice)
        if choice ~= "逐项输入属性" then return back and back() end
        local index = 0
        local function next_input()
            index = index + 1
            local spec = state.inputs[index]
            if not spec then
                vim.ui.select({ "是（默认）", "否（禁用）" }, { prompt = "2/5 是否启用" }, function(enabled)
                    state.enabled = enabled ~= "否（禁用）"
                    vim.ui.select({ "是（默认）", "否（隐藏）" }, { prompt = "2/5 是否可见" }, function(visible)
                        state.visible = visible ~= "否（隐藏）"
                        if not identifier_ok(state.name) then
                            return warn("控件名称必须是有效标识符（如 saveButton）")
                        end
                        choose_parent(ctx, state, function()
                            choose_props(ctx, state, back)
                        end)
                    end)
                end)
                return
            end
            vim.ui.input({ prompt = spec.prompt, default = state[spec.key] or "" }, function(value)
                if value == nil then return end
                state[spec.key] = vim.trim(value)
                next_input()
            end)
        end
        state.inputs = {
            { key = "name", prompt = "2/5 控件名称（objectName，如 saveButton）：" },
            { key = "text", prompt = "2/5 显示文本（直接回车跳过）：" },
            { key = "width", prompt = "2/5 宽度（直接回车跳过）：" },
            { key = "height", prompt = "2/5 高度（直接回车跳过）：" },
            { key = "tooltip", prompt = "2/5 工具提示（直接回车跳过）：" },
        }
        if layout_types[state.kind] then state.inputs = { state.inputs[1] } end
        next_input()
    end)
end

--- 步骤 3：父容器（.ui 树 / cpp 布局对象）+ 网格行列
function choose_parent(ctx, state, back)
    local parents = {}
    local ui_ref, ui_row, inline
    if state.mode == "ui" then
        local tree = M.collect_tree(ctx.xml)
        for i, item in ipairs(tree) do
            local child = tree[i + 1]
            local owns_child = child and child.depth > item.depth
            local special = item.kind == "QTabWidget" or item.kind == "QScrollArea" or item.kind == "QMainWindow"
                or item.kind == "QSplitter"
            local existing_layout = false
            for j = i + 1, #tree do
                if tree[j].depth <= item.depth then break end
                if tree[j].depth == item.depth + 1 and tree[j].element == "layout" then existing_layout = true end
            end
            if item.container and not item.spacer and (not item.self_closing or item.kind == "QWidget")
                and not (layout_types[state.kind] and (special or existing_layout))
                and not (item.kind == "QScrollArea" and owns_child)
                and item.kind ~= "QMainWindow" then
                parents[#parents + 1] = item
            end
        end
    else
        for i, line in ipairs(vim.split(ctx.source, "\n", { plain = true })) do
            local found, tail = line:match("([%w_]+%s*[%-%>%.]+)%s*setupUi%s*%(%s*this%s*%)%s*;%s*(.*)$")
            if found and not line:match("^%s*/") and (tail == "" or tail == "}") then
                ui_ref, ui_row, inline = found:gsub("%s+", ""), i, tail == "}"
                break
            end
        end
        if ui_ref then
            for _, item in ipairs(M.collect_tree(ctx.xml)) do
                if item.name and layout_types[item.kind] then
                    local expr = ui_ref .. item.name
                    parents[#parents + 1] = { path = expr, kind = item.kind, cpp_expr = expr, row = ui_row, inline = inline }
                end
            end
        end
        for _, item in ipairs(ctx.items) do
            -- Only use known layout APIs. Do not silently replace a scroll or central widget.
            if layout_types[item.class] or (item.class == "QSplitter" and not layout_types[state.kind])
                or (item.class == "QTabWidget" and not layout_types[state.kind]) then
                parents[#parents + 1] = { path = item.expr, kind = item.class, cpp_expr = item.expr, row = item.row }
            end
        end
    end
    local function proceed(parent)
        state.parent = parent
        if parent.kind:match("Grid") or parent.kind:match("Form") then
            vim.ui.input({ prompt = "3/5 行 row（默认 0）：", default = state.grid_row or "" }, function(row)
                if row == nil then return end
                state.grid_row = coordinate(vim.trim(row))
                vim.ui.input({ prompt = "3/5 列 column（默认 0）：", default = state.grid_col or "" }, function(col)
                    if col == nil then return end
                    state.grid_col = coordinate(vim.trim(col))
                    choose_binding(ctx, state, back)
                end)
            end)
            return
        end
        state.grid_row, state.grid_col = nil, nil
        choose_binding(ctx, state, back)
    end

    if #parents == 0 then
        if state.mode == "ui" then return warn(".ui 中没有可用容器") end
        local options, host = {}
        local tree = M.collect_tree(ctx.xml or "")
        local root = tree[1]
        if ui_row and root and not ctx.source:match("setLayout%s*%(") then
            if root.kind == "QMainWindow" then
                for _, item in ipairs(tree) do
                    if item.depth == 1 and item.kind == "QWidget" and item.name then
                        host = ui_ref .. item.name
                        break
                    end
                end
            elseif root.kind == "QWidget" or root.kind == "QDialog" then
                host = "this"
            end
            for _, item in ipairs(tree) do
                if item.element == "layout" then host = nil end
            end
        end
        if host then
            for _, layout in ipairs(LAYOUTS) do
                if layout_types[layout.kind] and layout.kind ~= "QFormLayout" then
                    table.insert(options, { kind = layout.kind, label = "创建" .. layout.label .. " → " .. host })
                end
            end
        end
        if root and ctx.ui then table.insert(options, { label = "切换到 .ui 模式" }) end
        if #options == 0 then return warn("无法确定布局的父窗口，请先创建布局") end
        return vim.ui.select(options, { prompt = "3/5 无可用布局", format_item = function(o) return o.label end },
            function(choice)
                if not choice then return end
                if not choice.kind then
                    state.mode = "ui"
                    return choose_parent(ctx, state, back)
                end
                local name = "widgetLayout"
                while name == state.name or ctx.source:find(name, 1, true) do name = name .. "2" end
                proceed({ path = choice.label, kind = choice.kind, cpp_expr = name, row = ui_row,
                    inline = inline, new_host = host })
            end)
    end
    local options = {}
    for _, item in ipairs(parents) do
        options[#options + 1] = {
            item = item,
            label = item.depth and ("%s%s  (%s:%d)"):format(("  "):rep(item.depth), item.path, item.kind, item.start_line)
                or ("%s  (%s)"):format(item.path, item.kind),
        }
    end
    vim.ui.select(options, { prompt = "3/5 选择父容器及布局", format_item = function(o) return o.label end },
    function(sel)
        if sel then proceed(sel.item) end
    end)
end

--- 步骤 4：信号槽绑定
function choose_binding(ctx, state, back)
    if layout_types[state.kind] or not ctx.cpp then
        state.binding = false
        return confirm_and_apply(ctx, state, back)
    end
    local options = {
        { key = "bind", label = "立即绑定信号槽（clicked 等，进入向导）" },
        { key = "skip", label = "暂不绑定（之后可用 <leader>Qs）" },
    }
    if back then
        options[#options + 1] = { key = "back", label = "← 返回上一步" }
    end
    vim.ui.select(options, { prompt = "4/5 是否绑定信号？· " .. state.kind, format_item = function(o) return o.label end },
    function(sel)
        if not sel then return end
        if sel.key == "back" then return back and back() end
        state.binding = sel.key == "bind"
        confirm_and_apply(ctx, state, function()
            choose_binding(ctx, state, back)
        end)
    end)
end

--- 步骤 5：预览并确认
function confirm_and_apply(ctx, state, back)
    local props = {
        name = state.name, text = state.text, width = state.width, height = state.height,
        tooltip = state.tooltip, enabled = state.enabled, visible = state.visible,
    }
    local widget_lines, var
    if state.mode == "ui" then
        for _, item in ipairs(M.collect_tree(ctx.xml)) do
            if item.name == state.name then return warn("控件名称已存在：" .. state.name) end
        end
    else
        for _, item in ipairs(ctx.items) do
            if item.name == state.name then return warn("变量名称已存在：" .. state.name) end
        end
    end
    if state.mode == "ui" then
        widget_lines = build_ui_lines(state.kind, props, state.parent, state.grid_row, state.grid_col)
    else
        widget_lines, var = build_cpp_lines(state.kind, props, state.parent.cpp_expr, state.parent.kind, state.grid_row, state.grid_col)
        if state.parent.new_host then
            table.insert(widget_lines, 1, ("auto *%s = new %s(%s);"):format(
                state.parent.cpp_expr, state.parent.kind, state.parent.new_host))
        end
    end

    local xaml_buf = editable(state.mode == "ui" and ctx.ui or ctx.cpp)
    if not xaml_buf then return end
    local target_path = state.mode == "ui" and ctx.ui or ctx.cpp
    local cur_lines = api.nvim_buf_get_lines(xaml_buf, 0, -1, false)
    local snapshot = state.mode == "ui" and ctx.xml or ctx.source
    if table.concat(cur_lines, "\n") ~= snapshot then
        return warn("文件已改动，请重新运行 :QtInsertWidget")
    end

    local replace_start, replace_end, insert_row
    if state.mode == "ui" then
        replace_start = state.parent.start_line
        replace_end = state.parent.end_line or state.parent.start_line
        insert_row = replace_start + 1
        -- 展开容器：在 </layout>/</widget> 前插入
        local slice = {}
        for l = replace_start, replace_end do
            slice[#slice + 1] = cur_lines[l] or ""
        end
        local indent = (slice[1] or ""):match("^%s*") .. " "
        local indented = {}
        for _, line in ipairs(widget_lines) do
            indented[#indented + 1] = indent .. line
        end
        if state.parent.self_closing then
            if not slice[1]:match("^%s*<widget[^>]*/>%s*$") then return warn("请先在 Designer 中展开容器") end
            slice[1] = slice[1]:gsub("/>%s*$", ">")
            slice[2] = slice[1]:match("^%s*") .. "</widget>"
        end
        local last = slice[#slice]
        if last:match("^%s*</") then
            local out = {}
            for idx = 1, #slice - 1 do out[#out + 1] = slice[idx] end
            vim.list_extend(out, indented)
            out[#out + 1] = last
            widget_lines = out
            insert_row = replace_start + #slice
        else
            local out = {}
            vim.list_extend(out, slice)
            vim.list_extend(out, indented)
            widget_lines = out
            insert_row = replace_end + 1
        end
        state.replace = { start = replace_start, stop = replace_end, lines = widget_lines,
            child_start = insert_row - 1, child_end = insert_row - 2 + #indented }
    else
        local anchor = state.parent.row
        if not anchor or not cur_lines[anchor] then return warn("无法定位父布局的创建位置") end
        local indent = cur_lines[anchor]:match("^%s*")
        local indented = {}
        if state.parent.inline then
            indented[1] = cur_lines[anchor]:gsub("%s*}%s*$", "")
            indent = indent .. "  "
        end
        for _, line in ipairs(widget_lines) do indented[#indented + 1] = indent .. line end
        if state.parent.inline then table.insert(indented, cur_lines[anchor]:match("^%s*") .. "}") end
        state.replace = { start = state.parent.inline and anchor or anchor + 1, stop = anchor, lines = indented,
            child_start = anchor + 1, child_end = anchor + #indented }
    end

    local summary = {
        "控件      " .. state.kind .. "  objectName=" .. state.name,
        "父容器    " .. state.parent.path,
        "生成方式  " .. (state.mode == "ui" and "修改 " .. vim.fs.basename(ctx.ui) or "生成 C++ 代码 → " .. vim.fs.basename(ctx.cpp)),
        "绑定      " .. (state.binding and "是（向导）" or "暂不"),
    }
    local actions = {
        { key = "confirm", label = "确认插入" },
        { key = "preview", label = "查看代码预览" },
        { key = "back", label = "返回上一步" },
        { key = "cancel", label = "取消" },
    }
    vim.ui.select(actions, {
        prompt = "5/5 预览并确认\n" .. table.concat(summary, "\n"),
        format_item = function(a) return a.label end,
    }, function(choice)
        if not choice then return end
        if choice.key == "back" then return back and back() end
        if choice.key == "cancel" then return end
        if choice.key == "preview" then
            local diff = { "--- a/" .. vim.fs.basename(target_path), "+++ b/" .. vim.fs.basename(target_path) }
            for _, line in ipairs(state.replace.lines) do
                diff[#diff + 1] = "+" .. line
            end
            local buf = api.nvim_create_buf(false, true)
            vim.bo[buf].bufhidden = "wipe"
            vim.bo[buf].filetype = "diff"
            api.nvim_buf_set_lines(buf, 0, -1, false, diff)
            vim.cmd("split")
            api.nvim_set_current_buf(buf)
            vim.cmd("resize " .. math.max(8, math.min(24, #diff)))
            vim.keymap.set("n", "q", function()
                vim.cmd("close")
                confirm_and_apply(ctx, state, back)
            end, { buffer = buf, nowait = true, desc = "返回确认界面" })
            return
        end

        if table.concat(api.nvim_buf_get_lines(xaml_buf, 0, -1, false), "\n") ~= snapshot then
            return warn("确认前文件已改动，请重新运行 :QtInsertWidget")
        end
        vim.bo[xaml_buf].buflisted = true
        api.nvim_buf_set_lines(xaml_buf, state.replace.start - 1, state.replace.stop, false, state.replace.lines)
        if state.mode == "cpp" then
            local headers = {}
            for _, kind in ipairs({ state.kind, state.parent.new_host and state.parent.kind }) do
                local header = "#include <" .. kind .. ">"
                if builtin[kind] and not snapshot:find(header, 1, true) and not vim.tbl_contains(headers, header) then
                    table.insert(headers, header)
                end
            end
            api.nvim_buf_set_lines(xaml_buf, 0, 0, false, headers)
            state.replace.child_start = state.replace.child_start + #headers
        end
        info(("已插入 %s（%d 行），请检查并保存"):format(state.kind, #state.replace.lines))
        if api.nvim_get_current_buf() ~= xaml_buf then
            vim.cmd("edit " .. vim.fn.fnameescape(target_path))
        end
        api.nvim_win_set_cursor(0, { state.replace.child_start, 0 })
        vim.cmd("normal! zz")

        if state.binding then
            local expr = state.mode == "ui" and ("ui->" .. state.name) or state.name
            vim.cmd("edit " .. vim.fn.fnameescape(ctx.cpp))
            require("qt-assistant.core.connections").connect_control(expr)
        end
    end)
end

--- 向导入口：:QtInsertWidget / <leader>Qi
function M.insert()
    local file = vim.fs.normalize(api.nvim_buf_get_name(0))
    local ctx, items = require("qt-assistant.core.connections").session(file)
    if not ctx and file:match("%.ui$") then
        ctx, items = { ui = file, xml = read(file), source = "" }, {}
    end
    if not ctx then return end
    if #items == 0 and (ctx.xml or "") == "" then
        return warn("未找到 .ui 或可绑定控件；请先创建界面（<leader>Qu）")
    end

    local function start(mode)
        if mode == "dynamic" or mode == "loader" then
            return require("qt-assistant.core.dynamic_widgets").open(ctx, CATALOG, custom_kinds(ctx), mode)
        end
        local state = { mode = mode, name = "", text = "", width = "", height = "", tooltip = "" }
        if mode == "cpp" then
            -- C++ 模式需要 ctx.items 供父容器枚举
            ctx.items = items
        end
        choose_kind(ctx, state, nil)
    end

    local has_ui = (ctx.xml or "") ~= ""
    local has_setup = ctx.source:match("setupUi%s*%(%s*this%s*%)") ~= nil
    local options = {
        { mode = "cpp", label = "直接生成 C++ 代码（new + addWidget）" },
        { mode = "dynamic", label = "动态创建控件或页面（启动 / 信号 / 页面切换）" },
        { mode = "loader", label = "加载外部 .ui 文件（QUiLoader，需链接 Qt UiTools）" },
    }
    if has_ui then
        if not has_setup then return start("ui") end
        table.insert(options, 1, { mode = "ui", label = "修改 .ui 文件（" .. vim.fs.basename(ctx.ui) .. "，Designer 兼容）" })
    end
    vim.ui.select(options, { prompt = "选择生成方式", format_item = function(o) return o.label end },
    function(sel)
        if sel then start(sel.mode) end
    end)
end

-- ==================== 控件管理器 ====================

local managers = {}

local function render(bufnr)
    local state = managers[bufnr]
    if not state then return end
    local lines = {
        ("控件管理器 · %s%s"):format(vim.fs.basename(state.ctx.ui or state.ctx.cpp),
            state.tree_mode == "cpp" and "  （C++ 模式）" or ""),
        "",
    }
    local row_map = {}
    local row = #lines
    for index, item in ipairs(state.tree) do
        row = row + 1
        row_map[row] = index
        local display = item.name and ("#" .. item.name) or (item.cpp_expr or item.kind)
        local extra = item.props and item.props.text and ('  "' .. item.props.text .. '"') or ""
        lines[#lines + 1] = ("%s%s%s  (%s:%d)"):format(("  "):rep(item.depth or 0), display, extra, item.kind, item.start_line)
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = "Enter 定位   a 添加   g 动态管理   e 属性   r 重命名   m 移动   c 复制   d 删除   b 绑定   k 检查   q 关闭"
    api.nvim_buf_set_lines(bufnr, 0, -1, false, lines)
    vim.bo[bufnr].modified = false
    state.row_map = row_map
end

local function entry_at_cursor(bufnr)
    local state = managers[bufnr]
    if not state then return nil end
    local row = api.nvim_win_get_cursor(0)[1]
    local index = state.row_map and state.row_map[row]
    return index and state.tree[index] or nil
end

--- 判断管理器条目是否来自 C++ 平铺模式
local function is_cpp_entry(item)
    return item.element == "cpp"
end

--- 重命名 .ui 控件并同步 cpp 的 ui-> 引用
local function rename_widget(ctx, item, new_name)
    if not identifier_ok(new_name) then
        return warn("新名称必须是有效标识符")
    end
    if item.name == new_name or not item.name then
        return
    end
    if is_cpp_entry(item) then
        return warn("C++ 模式控件请在源码中直接修改变量名")
    end
    local buf = editable(ctx.ui)
    if not buf then return end
    local lines = api.nvim_buf_get_lines(buf, 0, -1, false)
    if table.concat(lines, "\n") ~= ctx.xml then return warn("界面已改动，请重新打开控件管理器") end
    if item.depth == 0 then return warn("请在 Designer 中修改窗体的根对象名称") end
    for _, x in ipairs(M.collect_tree(table.concat(lines, "\n"))) do
        if x.name == new_name then return warn("控件名称已存在：" .. new_name) end
    end
    local start_line, end_line = block_range(lines, item)
    local block_text = table.concat(vim.list_slice(lines, start_line, end_line), "\n")
    local new_block = block_text:gsub('(name%s*=%s*")' .. item.name:gsub("%W", "%%%0") .. '"', "%1" .. new_name .. '"', 1)
    api.nvim_buf_set_lines(buf, start_line - 1, end_line, false, vim.split(new_block, "\n", { plain = true }))

    -- 同步 cpp 的 ui->old 引用（项目内有缓冲的文件）
    local replaced = 0
    local cpp_buf = ctx.cpp and editable(ctx.cpp) or -1
    if cpp_buf and cpp_buf >= 0 and api.nvim_buf_is_loaded(cpp_buf) then
        local text = table.concat(api.nvim_buf_get_lines(cpp_buf, 0, -1, false), "\n")
        local count = 0
        local new_text = text:gsub("ui%->" .. item.name:gsub("%W", "%%%0") .. "%f[^%w_]", function()
            count = count + 1
            return "ui->" .. new_name
        end)
        if count > 0 then
            replaced = count
            api.nvim_buf_set_lines(cpp_buf, 0, -1, false, vim.split(new_text, "\n", { plain = true }))
        end
    end
    info(("已重命名 %s → %s%s"):format(item.name, new_name,
        replaced > 0 and ("，同步 %d 处 ui-> 引用"):format(replaced) or ""))
end

local function move_widget(ctx, item, target)
    if not ctx.ui or target.cpp_expr or item.cpp_expr or item.depth == 0 then
        return warn("只支持移动 .ui 中的子控件")
    end
    if target.start_line >= item.start_line and target.start_line <= item.end_line then
        return warn("不能把控件移动到自己的子树内")
    end
    local buf = editable(ctx.ui)
    if not buf then return end
    local lines = api.nvim_buf_get_lines(buf, 0, -1, false)
    if table.concat(lines, "\n") ~= ctx.xml then return warn("界面已改动，请重新打开控件管理器") end
    if target.self_closing or target.kind == "QMainWindow" or target.kind == "QScrollArea"
        or target.kind == "QTabWidget" or target.kind == "QFormLayout" or target.kind == "QGridLayout" then
        return warn("该目标需要指定内容区域或网格位置，请在 Designer 中移动")
    end
    if item.element == "layout" and target.element ~= "layout" then
        return warn("请使用 Designer 调整容器的顶层布局")
    end
    local finish = target.end_line
    if not finish or not lines[finish]:match("^%s*</[wl]") then
        return warn("该容器的 XML 不适合自动移动，请使用 Designer")
    end
    local first, last = block_range(lines, item)
    local child = vim.list_slice(lines, item.start_line, item.end_line)
    if #child == 0 then return end
    local indent = lines[finish]:match("^%s*") .. " "
    local leading = child[1]:match("^%s*")
    for i, line in ipairs(child) do
        child[i] = indent .. (line:sub(1, #leading) == leading and line:sub(#leading + 1) or line)
    end
    if target.element == "layout" then
        table.insert(child, 1, indent .. "<item>")
        child[#child + 1] = indent .. "</item>"
    end
    for l = last, first, -1 do table.remove(lines, l) end
    if finish > last then finish = finish - (last - first + 1) end
    for i, line in ipairs(child) do table.insert(lines, finish+i-1, line) end
    api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    info(("已移动 %s → %s"):format(item.name or item.kind, target.path))
end

--- 复制子树并分配整份表单内唯一的对象名。
local function copy_widget(ctx, item)
    if not ctx.ui or is_cpp_entry(item) or item.depth == 0 then return warn("只支持复制 .ui 子控件") end
    local buf = editable(ctx.ui)
    if not buf then return end
    local lines = api.nvim_buf_get_lines(buf, 0, -1, false)
    if table.concat(lines, "\n") ~= ctx.xml then return warn("界面已改动，请重新打开控件管理器") end
    local first, last = block_range(lines, item)
    if first < item.start_line and not lines[first]:match("^%s*<item>%s*$") then
        return warn("复制到网格或表单布局需要另选位置，请在 Designer 中操作")
    end
    local used = {}
    for _, x in ipairs(M.collect_tree(ctx.xml)) do if x.name then used[x.name] = true end end
    local block = table.concat(vim.list_slice(lines, first, last), "\n")
    block = block:gsub('(<[%w_]+[^>]*%sname%s*=%s*")([%a_][%w_]*)(")', function(tag, name, close)
        if not (tag:match("^<widget%f[%W]") or tag:match("^<layout%f[%W]") or tag:match("^<spacer%f[%W]")) then
            return tag .. name .. close
        end
        local copy, counter = name .. "_copy", 1
        while used[copy] do counter = counter + 1; copy = name .. "_copy" .. counter end
        used[copy] = true
        return tag .. copy .. close
    end)
    api.nvim_buf_set_lines(buf, last, last, false, vim.split(block, "\n", { plain = true }))
    info("已复制控件子树")
end

--- 删除 .ui 控件（保留槽函数）
local function delete_widget(ctx, item)
    if not ctx.ui or is_cpp_entry(item) or item.depth == 0 then return warn("只支持删除 .ui 子控件") end
    local buf = editable(ctx.ui)
    if not buf then return end
    local lines = api.nvim_buf_get_lines(buf, 0, -1, false)
    if table.concat(lines, "\n") ~= ctx.xml then return warn("界面已改动，请重新打开控件管理器") end
    local s, e = block_range(lines, item)
    api.nvim_buf_set_lines(buf, s - 1, e, false, {})
    if item.name then
        info(("已删除 %s（引用它的 ui->%s 与槽函数需自行调整）"):format(item.name, item.name))
    else
        info("已删除该元素")
    end
end

--- 控件管理器入口：:QtWidgets / <leader>QI
function M.show(file)
    local ctx = require("qt-assistant.core.connections").session(
        vim.fs.normalize(file or api.nvim_buf_get_name(0)))
    if not ctx then
        local path = file or api.nvim_buf_get_name(0)
        if not path:match("%.ui$") then return false end
        ctx = { ui = path, xml = read(path) }
    end
    local tree, tree_mode
    if (ctx.xml or "") ~= "" then
        tree = M.catalog(ctx)
        tree_mode = "ui"
    else
        tree = M.catalog(ctx)
        tree_mode = "cpp"
    end
    if #tree == 0 then
        return warn("没有可管理的控件；先用 <leader>Qi 插入或 <leader>Qu 创建界面")
    end
    local name = "qt-widgets://" .. (ctx.ui or ctx.cpp)
    local bufnr = vim.fn.bufnr(name)
    if bufnr < 0 then
        bufnr = api.nvim_create_buf(false, true)
        api.nvim_buf_set_name(bufnr, name)
    end
    vim.bo[bufnr].buftype = "nofile"
    vim.bo[bufnr].bufhidden = "wipe"
    vim.bo[bufnr].swapfile = false
    managers[bufnr] = { ctx = ctx, tree = tree, tree_mode = tree_mode }
    api.nvim_create_autocmd("BufWipeout", { buffer = bufnr, once = true,
        callback = function() managers[bufnr] = nil end })


    local function refresh()
        if ctx.ui then ctx.xml = read(ctx.ui) end
        managers[bufnr].tree = M.catalog(ctx)
        render(bufnr)
    end

    vim.keymap.set("n", "<cr>", function()
        local entry = entry_at_cursor(bufnr)
        if entry then
            vim.cmd("close")
            local path = entry.element == "cpp" and ctx.cpp or ctx.ui
            if vim.fn.filereadable(path) == 1 or vim.fn.bufloaded(path) == 1 then
                vim.cmd("edit " .. vim.fn.fnameescape(path))
                api.nvim_win_set_cursor(0, { entry.start_line, 0 })
                vim.cmd("normal! zz")
            else
                warn("定位文件不存在：" .. path)
            end
        end
    end, { buffer = bufnr, desc = "定位控件" })
    vim.keymap.set("n", "a", function()
        vim.cmd("close")
        M.insert()
    end, { buffer = bufnr, desc = "插入控件（向导）" })
    vim.keymap.set("n", "g", function()
        if not ctx.cpp then return warn("动态管理需要配套 C++ 源文件") end
        local selected = entry_at_cursor(bufnr)
        vim.cmd("close")
        local fresh = require("qt-assistant.core.connections").session(ctx.cpp)
        if fresh then
            require("qt-assistant.core.dynamic_widgets").open(fresh, CATALOG, custom_kinds(fresh), "manage", selected)
        end
    end, { buffer = bufnr, desc = "动态创建、替换或移除控件" })
    vim.keymap.set("n", "e", function()
        local entry = entry_at_cursor(bufnr)
        if entry then
            vim.cmd("close")
            M.properties(ctx.ui, entry)
        end
    end, { buffer = bufnr, desc = "编辑控件属性" })
    vim.keymap.set("n", "r", function()
        local entry = entry_at_cursor(bufnr)
        if entry then
            vim.ui.input({ prompt = "新名称（同步 ui-> 引用）：", default = entry.name or "" }, function(value)
                value = vim.trim(value or "")
                if value ~= "" then
                    rename_widget(managers[bufnr].ctx, entry, value)
                    refresh()
                end
            end)
        end
    end, { buffer = bufnr, desc = "重命名并同步引用" })
    vim.keymap.set("n", "m", function()
        local state = managers[bufnr]
        local entry = entry_at_cursor(bufnr)
        if not entry then return end
        local parents = {}
        for _, cand in ipairs(state.tree) do
            if cand ~= entry and cand.container and not cand.cpp_expr
                and not (cand.start_line >= entry.start_line and (cand.end_line or cand.start_line) <= (entry.end_line or entry.start_line)) then
                parents[#parents + 1] = cand
            end
        end
        vim.ui.select(parents, {
            prompt = "移动到哪个父容器：",
            format_item = function(cand)
                return ("%s%s  (%s:%d)"):format(("  "):rep(cand.depth or 0), cand.path, cand.kind, cand.start_line)
            end,
        }, function(target)
            if target then
                move_widget(state.ctx, entry, target)
                refresh()
            end
        end)
    end, { buffer = bufnr, desc = "移动控件" })
    vim.keymap.set("n", "c", function()
        local entry = entry_at_cursor(bufnr)
        if entry then
            copy_widget(managers[bufnr].ctx, entry)
            refresh()
        end
    end, { buffer = bufnr, desc = "复制控件" })
    vim.keymap.set("n", "d", function()
        local entry = entry_at_cursor(bufnr)
        if entry then
            delete_widget(managers[bufnr].ctx, entry)
            refresh()
        end
    end, { buffer = bufnr, desc = "删除控件（保留槽函数）" })
    vim.keymap.set("n", "b", function()
        local entry = entry_at_cursor(bufnr)
        if entry then
            vim.cmd("close")
            if not ctx.cpp then return info("此 .ui 没有配套 C++ 文件") end
            local em = require("qt-assistant.core.events_manager")
            local data = em.collect_current(ctx.cpp)
            if not data then return end
            local bound = {}
            for _, e in ipairs(data.entries) do
                if e.expr == entry.path or e.expr == ("ui->" .. tostring(entry.name)) then
                    bound[#bound + 1] = e
                end
            end
            if #bound == 0 then
                return info(("%s 还没有信号槽连接"):format(entry.name or entry.path or entry.kind))
            end
            vim.ui.select(bound, {
                prompt = "已绑定（回车跳转槽函数）：",
                format_item = function(e)
                    return ("%s → %s  %s"):format(e.signal, e.slot, e.exists and "✓" or "✗ 缺失")
                end,
            }, function(e)
                if e then em.jump_to_slot() end
            end)
        end
    end, { buffer = bufnr, desc = "查看已绑定信号槽" })
    vim.keymap.set("n", "k", function()
        local state = managers[bufnr]
        local seen, dup = {}, {}
        for _, item in ipairs(state.tree) do
            if item.name then
                if seen[item.name] then dup[#dup + 1] = item.name end
                seen[item.name] = true
            end
        end
        local missing = 0
        local em = require("qt-assistant.core.events_manager")
        local data = state.ctx.cpp and em.collect_current(state.ctx.cpp)
        if data then
            for _, e in ipairs(data.entries) do
                if not e.exists and not e.lambda then missing = missing + 1 end
            end
        end
        if #dup == 0 and missing == 0 then
            info(("检查通过 ✓（%d 个元素，无重复名称，连接完整）"):format(#state.tree))
        else
            local parts = {}
            if #dup > 0 then parts[#parts + 1] = "重复名称: " .. table.concat(dup, ", ") end
            if missing > 0 then
                parts[#parts + 1] = missing .. " 个槽函数缺失（:QtCheckConnections 查看）"
            end
            vim.notify("Qt 控件检查：\n" .. table.concat(parts, "\n"), vim.log.levels.WARN)
        end
    end, { buffer = bufnr, desc = "检查重复名称与失效引用" })
    vim.keymap.set("n", "q", function()
        vim.cmd("close")
    end, { buffer = bufnr, desc = "关闭控件管理器" })

    render(bufnr)
    for _, win in ipairs(api.nvim_list_wins()) do
        if api.nvim_win_get_buf(win) == bufnr then
            api.nvim_set_current_win(win)
            return true
        end
    end
    vim.cmd("split")
    api.nvim_set_current_buf(bufnr)
    vim.cmd("resize " .. math.min(24, math.max(10, #tree + 5)))
    api.nvim_win_set_cursor(0, { 4, 0 })
    return true
end

-- ==================== 属性编辑 ====================

local apply_property

--- 编辑 .ui 控件属性：:QtWidgetProperties / <leader>Qv（.ui 文件内光标定位）
--- @param ui_path? string
--- @param item? table 管理器传入
function M.properties(ui_path, item)
    local current = vim.fs.normalize(ui_path or api.nvim_buf_get_name(0))
    if not current:match("%.ui$") then
        return warn("请在 .ui 文件中使用（控件管理器里按 e 也可以）")
    end
    local buf = editable(current)
    if not buf then return end
    local lines = api.nvim_buf_get_lines(buf, 0, -1, false)
    local row = api.nvim_win_get_cursor(0)[1]
    local tree = M.collect_tree(table.concat(lines, "\n"))
    local target = item
    if not target then
        for _, cand in ipairs(tree) do
            if row >= cand.start_line and row <= (cand.end_line or cand.start_line) and cand.name and (not target or cand.depth >= target.depth) then
                target = cand
            end
        end
    end
    if not target or not target.name then
        return warn("光标处没有具名控件")
    end
    if target.self_closing or target.element ~= "widget" then return warn("请在 Designer 中编辑此项属性") end
    local s, e = target.start_line, target.end_line
    local limit = e
    for _, cand in ipairs(tree) do
        if cand.start_line > s and cand.start_line < limit and cand.depth > target.depth then
            limit = cand.start_line - 1
        end
    end
    local props, order = parse_properties(lines, s, limit)

    local COMMON = { "toolTip", "minimumSize", "enabled", "visible" }
    if text_setters[target.kind] then COMMON[#COMMON + 1] = target.kind == "QGroupBox" and "title" or "text" end
    local options = {}
    for _, name in ipairs(order) do
        options[#options + 1] = { name = name, label = name .. " = " .. (props[name] or "") .. "（修改）" }
    end
    for _, name in ipairs(COMMON) do
        if not props[name] then
            options[#options + 1] = { name = name, label = name .. "（添加）" }
        end
    end
    vim.ui.select(options, {
        prompt = "编辑属性 · " .. target.name,
        format_item = function(o) return o.label end,
    }, function(sel)
        if not sel then return end
        local function request_value(default, cb)
            vim.ui.input({ prompt = sel.name .. " 的值：", default = default or "" }, function(value)
                if value ~= nil then cb(value) end
            end)
        end
        if sel.name == "minimumSize" then
            return request_value(props[sel.name], function(value)
                local w = value:match("^(%d+)") or "0"
                local h = value:match("x(%d+)$") or w
                apply_property(buf, lines, s, e, target.name, sel.name, w .. "," .. h, true, limit)
            end)
        end
        request_value(props[sel.name], function(value)
            apply_property(buf, lines, s, e, target.name, sel.name, value, false, limit)
        end)
    end)
end

--- 写回单个属性（新值 / 新增）；is_size 时 value 为 "w,h"
apply_property = function(buf, lines, start_line, end_line, widget_name, prop, value, is_size, property_end)
    if not vim.deep_equal(lines, api.nvim_buf_get_lines(buf, 0, -1, false)) then
        return warn("界面已改动，请重新打开属性编辑器")
    end
    local inner
    if is_size then
        local w, h = value:match("^(%d+),%s*(%d+)$")
        inner = {
            ' <property name="' .. prop .. '">',
            '  <size>',
            '   <width>' .. (w or "0") .. '</width>',
            '   <height>' .. (h or w or "0") .. '</height>',
            '  </size>',
            ' </property>',
        }
    elseif prop == "enabled" or prop == "visible" then
        if value ~= "true" and value ~= "false" then return warn("这里只能写 true 或 false") end
        inner = {
            ' <property name="' .. prop .. '">',
            '  <bool>' .. value .. '</bool>',
            ' </property>',
        }
    elseif prop ~= "text" and prop ~= "toolTip" and prop ~= "title" and tonumber(value) then
        inner = {
            ' <property name="' .. prop .. '">',
            '  <number>' .. value .. '</number>',
            ' </property>',
        }
    else
        inner = {
            ' <property name="' .. prop .. '">',
            '  <string>' .. xml_escape(value) .. '</string>',
            ' </property>',
        }
    end
    -- 找到已有属性行并替换；否则插到 </widget> 前
    local prop_start, prop_end
    for l = start_line, property_end or end_line do
        if (lines[l] or ""):match('<property%s+name%s*=%s*"' .. prop .. '"') then
            prop_start = l
            local m = l
            while m <= end_line do
                if (lines[m] or ""):match("^%s*</property>%s*$") then
                    prop_end = m
                    break
                end
                m = m + 1
            end
            break
        end
    end
    if prop_start and prop_end then
        api.nvim_buf_set_lines(buf, prop_start - 1, prop_end, false, inner)
    else
        local close_line
        for l = end_line, start_line, -1 do
            if (lines[l] or ""):match("^%s*</widget>%s*$") then
                close_line = l
                break
            end
        end
        if not close_line then
            return warn("无法定位 </widget>")
        end
        api.nvim_buf_set_lines(buf, close_line - 1, close_line - 1, false, inner)
    end
    info(('%s.%s = "%s" 已写入（请检查并保存）'):format(widget_name, prop, value))
end

-- 供测试使用
M.test_build_ui = build_ui_lines
M.test_build_cpp = build_cpp_lines
M.test_parse_properties = parse_properties
M.test_catalog = function() return vim.deepcopy(CATALOG), vim.deepcopy(LAYOUTS) end

return M
