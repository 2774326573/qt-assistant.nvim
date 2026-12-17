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

-- ==================== .ui 树解析 ====================

--- 收集 .ui 的 widget/layout 元素树（行号与原文对齐；<item> 包装透明处理）
--- @param xml string
--- @return table[]
function M.collect_tree(xml)
    local clean = (xml or ""):gsub("<!%-%-.-%-%->", "")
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
                    container = true,
                }
                table.insert(stack, #items)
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
        if above:match("^%s*<item%s+row=") then start_line = start_line - 1 end
        local below = lines[end_line + 1] or ""
        if below:match("^%s*</item>%s*$") then end_line = end_line + 1 end
    end
    return start_line, end_line
end

--- 解析 .ui 某控件块内的属性表 { name = value }（string/bool/number）
local function parse_properties(lines, start_line, end_line)
    local props, order = {}, {}
    for l = start_line, end_line do
        local name = (lines[l] or ""):match('<property%s+name%s*=%s*"([^"]+)"')
        if name and not props[name] then
            local value
            for m = l + 1, math.min(end_line, l + 6) do
                local inner = lines[m] or ""
                value = inner:match("<string>(.*)</string>")
                    or inner:match("<bool>(%w+)</bool>")
                    or inner:match("<number>(%-?%d+)</number>")
                if value then break end
                local w = inner:match("<width>(%d+)</width>")
                local h = inner:match("<height>(%d+)</height>")
                if w and h then
                    value = w .. "x" .. h
                    break
                end
            end
            props[name] = value or ""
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
    local grid_form = parent and parent.element == "layout"
        and (parent.kind:match("Grid") or parent.kind:match("Form"))
    if grid_form then
        lines[#lines + 1] = ('<item row="%d" column="%d">'):format(row or 0, col or 0)
    end
    lines[#lines + 1] = ('<widget class="%s" name="%s">'):format(kind, props.name)
    if props.text and props.text ~= "" then
        lines[#lines + 1] = ' <property name="text">'
        lines[#lines + 1] = '  <string>' .. props.text .. '</string>'
        lines[#lines + 1] = ' </property>'
    end
    if props.tooltip and props.tooltip ~= "" then
        lines[#lines + 1] = ' <property name="toolTip">'
        lines[#lines + 1] = '  <string>' .. props.tooltip .. '</string>'
        lines[#lines + 1] = ' </property>'
    end
    if (tonumber(props.width) or 0) > 0 and (tonumber(props.height) or 0) > 0 then
        lines[#lines + 1] = ' <property name="minimumSize">'
        lines[#lines + 1] = '  <size>'
        lines[#lines + 1] = '   <width>' .. props.width .. '</width>'
        lines[#lines + 1] = '   <height>' .. props.height .. '</height>'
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
    if grid_form then
        lines[#lines + 1] = '</item>'
    end
    return lines
end

--- C++ 模式：生成 new + 属性设置 + addWidget 代码行
local function build_cpp_lines(kind, props, parent_expr)
    local var = props.name
    local text = (props.text and props.text ~= "") and ('tr("' .. props.text .. '"), ') or ""
    local lines = {
        ("auto *%s = new %s(%sthis);"):format(var, kind, text),
        ('%s->setObjectName("%s");'):format(var, var),
    }
    if (tonumber(props.width) or 0) > 0 and (tonumber(props.height) or 0) > 0 then
        lines[#lines + 1] = ('%s->setFixedSize(%d, %d);'):format(var, props.width, props.height)
    end
    if props.tooltip and props.tooltip ~= "" then
        lines[#lines + 1] = ('%s->setToolTip(tr("%s"));'):format(var, props.tooltip)
    end
    if props.enabled == false then
        lines[#lines + 1] = ('%s->setEnabled(false);'):format(var)
    end
    if props.visible == false then
        lines[#lines + 1] = ('%s->setVisible(false);'):format(var)
    end
    lines[#lines + 1] = ('%s->addWidget(%s);'):format(parent_expr, var)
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
                if kind == "" then return end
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
                    state.enabled = enabled == "否（禁用）" and false or nil
                    vim.ui.select({ "是（默认）", "否（隐藏）" }, { prompt = "2/5 是否可见" }, function(visible)
                        state.visible = visible == "否（隐藏）" and false or nil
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
                state[spec.key] = vim.trim(value or "")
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
        next_input()
    end)
end

--- 步骤 3：父容器（.ui 树 / cpp 布局对象）+ 网格行列
function choose_parent(ctx, state, back)
    local parents = {}
    if state.mode == "ui" then
        for _, item in ipairs(M.collect_tree(ctx.xml)) do
            if item.container and not item.spacer then
                parents[#parents + 1] = item
            end
        end
    else
        for _, item in ipairs(ctx.items) do
            if item.class:match("Layout$") or item.class:match("Widget$") or item.class:match("Splitter$")
                or item.class:match("ScrollArea$") or item.class:match("Frame$") or item.class:match("Box$") then
                parents[#parents + 1] = { path = item.expr, kind = item.class, cpp_expr = item.expr }
            end
        end
    end
    if #parents == 0 then
        return warn(state.mode == "ui" and ".ui 中没有可用容器" or "源码中没有可用的布局对象（先创建布局或改用 .ui 模式）")
    end

    local function proceed(parent)
        state.parent = parent
        if parent.kind:match("Grid") or parent.kind:match("Form") then
            vim.ui.input({ prompt = "3/5 行 row（默认 0）：", default = state.grid_row or "" }, function(row)
                state.grid_row = tonumber(vim.trim(row or "")) or 0
                vim.ui.input({ prompt = "3/5 列 column（默认 0）：", default = state.grid_col or "" }, function(col)
                    state.grid_col = tonumber(vim.trim(col or "")) or 0
                    choose_binding(ctx, state, back)
                end)
            end)
            return
        end
        state.grid_row, state.grid_col = nil, nil
        choose_binding(ctx, state, back)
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
        widget_lines = build_ui_lines(state.kind, props, state.parent, state.grid_row, state.grid_col)
    else
        widget_lines, var = build_cpp_lines(state.kind, props, state.parent.cpp_expr)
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
            child_start = replace_start + #slice, child_end = replace_start + #slice - 2 + #indented }
    else
        -- C++：插到 setupUi 之后
        local setup_row
        for i, line in ipairs(cur_lines) do
            if line:match("setupUi%s*%(%s*this%s*%)") then
                setup_row = i
                break
            end
        end
        if not setup_row then
            return warn("未找到 setupUi(this)，无法确定插入位置；可改用 .ui 模式")
        end
        local indent = (cur_lines[setup_row] or ""):match("^%s*")
        local indented = {}
        for _, line in ipairs(widget_lines) do
            indented[#indented + 1] = indent .. line
        end
        state.replace = { start = setup_row, stop = setup_row, lines = indented,
            child_start = setup_row + 1, child_end = setup_row + #indented }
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
            pcall(vim.bo, buf, "filetype", "diff")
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

        vim.bo[xaml_buf].buflisted = true
        api.nvim_buf_set_lines(xaml_buf, state.replace.start - 1, state.replace.stop, false, state.replace.lines)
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
    if not ctx then return end
    if #items == 0 and (ctx.xml or "") == "" then
        return warn("未找到 .ui 或可绑定控件；请先创建界面（<leader>Qu）")
    end

    local function start(mode)
        local state = { mode = mode, name = "", text = "", width = "", height = "", tooltip = "" }
        if mode == "cpp" then
            -- C++ 模式需要 ctx.items 供父容器枚举
            ctx.items = items
        end
        choose_kind(ctx, state, nil)
    end

    local has_ui = (ctx.xml or "") ~= ""
    local has_setup = ctx.source:match("setupUi%s*%(%s*this%s*%)") ~= nil
    if not has_ui then
        return start("cpp")
    end
    local options = {
        { mode = "ui", label = "修改 .ui 文件（" .. vim.fs.basename(ctx.ui) .. "，Designer 兼容）" },
        { mode = "cpp", label = "直接生成 C++ 代码（new + addWidget）" },
    }
    if not has_setup then
        return start("ui")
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
    lines[#lines + 1] = "Enter 定位   a 添加   e 属性   r 重命名   m 移动   c 复制   d 删除   b 绑定   k 检查   q 关闭"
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
    local start_line, end_line = block_range(lines, item)
    local block_text = table.concat(vim.list_slice(lines, start_line, end_line), "\n")
    local new_block = block_text:gsub('(name%s*=%s*")' .. item.name:gsub("%W", "%%%0") .. '"', "%1" .. new_name .. '"', 1)
    api.nvim_buf_set_lines(buf, start_line - 1, end_line, false, vim.split(new_block, "\n", { plain = true }))

    -- 同步 cpp 的 ui->old 引用（项目内有缓冲的文件）
    local replaced = 0
    local cpp_buf = vim.fn.bufnr(ctx.cpp)
    if cpp_buf >= 0 and api.nvim_buf_is_loaded(cpp_buf) then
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
    if target.cpp_expr or item.cpp_expr then
        return warn("C++ 模式请直接在源码中调整 addWidget 位置")
    end
    local buf = editable(ctx.ui)
    if not buf then return end
    local lines = api.nvim_buf_get_lines(buf, 0, -1, false)
    local s, e = block_range(lines, item)
    if s >= target.start_line and e <= (target.end_line or target.start_line) then
        return warn("不能把控件移动到它自己的子树内")
    end
    local block = {}
    for l = s, e do
        block[#block + 1] = (lines[l] or ""):gsub("^%s*", "")
    end
    api.nvim_buf_set_lines(buf, s - 1, e, false, {})
    lines = api.nvim_buf_get_lines(buf, 0, -1, false)
    local delta = e - s + 1
    local target_entry = vim.deepcopy(target)
    if target_entry.start_line > e then
        target_entry.start_line = target_entry.start_line - delta
        target_entry.end_line = (target_entry.end_line or target_entry.start_line) - delta
    end
    -- 重新生成插入（保持 grid/item 包装）
    local kind, props = item.kind, item.props or {}
    local parent = target_entry
    local row, col = (props.row or 0), 0
    local child = build_ui_lines(kind, {
        name = item.name, text = props.text, tooltip = props.toolTip,
        width = (props.minimumSize or ""):match("^(%d+)x"), height = (props.minimumSize or ""):match("x(%d+)$"),
        enabled = props.enabled == "false" and false or nil,
        visible = props.visible == "false" and false or nil,
    }, parent, row, col)
    -- 直接在容器闭合前插入（缩进重排）
    local slice = {}
    for l = parent.start_line, (parent.end_line or parent.start_line) do
        slice[#slice + 1] = lines[l] or ""
    end
    local indent = (slice[1] or ""):match("^%s*") .. " "
    local indented = {}
    for _, line in ipairs(child) do
        indented[#indented + 1] = indent .. line
    end
    local last = slice[#slice]
    local out
    if last:match("^%s*</") then
        out = {}
        for idx = 1, #slice - 1 do out[#out + 1] = slice[idx] end
        vim.list_extend(out, indented)
        out[#out + 1] = last
        api.nvim_buf_set_lines(buf, parent.start_line - 1, parent.start_line + #slice - 1, false, out)
    else
        out = {}
        vim.list_extend(out, slice)
        vim.list_extend(out, indented)
        api.nvim_buf_set_lines(buf, parent.start_line - 1, parent.start_line + #slice - 1, false, out)
    end
    info(("已移动 %s → %s"):format(item.name or item.kind, target.path))
end

--- 复制 .ui 控件（name 加后缀）
local function copy_widget(ctx, item)
    local buf = editable(ctx.ui)
    if not buf then return end
    local lines = api.nvim_buf_get_lines(buf, 0, -1, false)
    local s, e = block_range(lines, item)
    local block = {}
    for l = s, e do
        block[#block + 1] = lines[l] or ""
    end
    local text = table.concat(block, "\n")
    local suffix = "_copy"
    local attempt = 0
    while text:find('name="' .. (item.name or "") .. suffix .. '"') do
        attempt = attempt + 1
        suffix = "_copy" .. attempt
    end
    if item.name then
        text = text:gsub('(name%s*=%s*")' .. item.name:gsub("%W", "%%%0") .. '"', "%1" .. item.name .. suffix .. '"', 1)
    end
    local copies = vim.split(text, "\n", { plain = true })
    api.nvim_buf_set_lines(buf, e, e, false, copies)
    info(("已复制 %s%s"):format(item.name or item.kind, item.name and (" → " .. item.name .. suffix) or ""))
end

--- 删除 .ui 控件（保留槽函数）
local function delete_widget(ctx, item)
    local buf = editable(ctx.ui)
    if not buf then return end
    local lines = api.nvim_buf_get_lines(buf, 0, -1, false)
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
    local ctx, items = require("qt-assistant.core.connections").session(
        vim.fs.normalize(file or api.nvim_buf_get_name(0)))
    if not ctx then return false end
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
    local name = "qt-widgets://" .. vim.fs.basename(ctx.ui or ctx.cpp)
    local bufnr = vim.fn.bufnr(name)
    if bufnr < 0 then
        bufnr = api.nvim_create_buf(false, true)
        api.nvim_buf_set_name(bufnr, name)
    end
    vim.bo[bufnr].buftype = "nofile"
    vim.bo[bufnr].bufhidden = "wipe"
    vim.bo[bufnr].swapfile = false
    managers[bufnr] = { ctx = ctx, tree = tree, tree_mode = tree_mode }

    local function refresh()
        managers[bufnr].tree = M.catalog(managers[bufnr].ctx)
        render(bufnr)
    end

    vim.keymap.set("n", "<cr>", function()
        local entry = entry_at_cursor(bufnr)
        if entry then
            vim.cmd("close")
            local path = entry.element == "cpp" and managers[bufnr].ctx.cpp or managers[bufnr].ctx.ui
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
    vim.keymap.set("n", "e", function()
        local entry = entry_at_cursor(bufnr)
        if entry then
            vim.cmd("close")
            M.properties(managers[bufnr].ctx.ui, entry)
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
            local em = require("qt-assistant.core.events_manager")
            local data = em.collect_current(managers[bufnr].ctx.cpp)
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
        local data = em.collect_current(state.ctx.cpp)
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
            if row >= cand.start_line and row <= (cand.end_line or cand.start_line) and cand.name then
                target = cand
                break
            end
        end
    end
    if not target or not target.name then
        return warn("光标处没有具名控件")
    end
    local s, e = block_range(lines, target)
    local props, order = parse_properties(lines, s, e)

    local COMMON = { "text", "toolTip", "minimumSize", "enabled", "visible" }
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
                value = vim.trim(value or "")
                if value ~= "" then cb(value) end
            end)
        end
        if sel.name == "minimumSize" then
            return request_value(props[sel.name], function(value)
                local w = value:match("^(%d+)") or "0"
                local h = value:match("x(%d+)$") or w
                apply_property(buf, lines, s, e, target.name, sel.name, w .. "," .. h, true)
            end)
        end
        request_value(props[sel.name], function(value)
            apply_property(buf, lines, s, e, target.name, sel.name, value)
        end)
    end)
end

--- 写回单个属性（新值 / 新增）；is_size 时 value 为 "w,h"
function apply_property(buf, lines, start_line, end_line, widget_name, prop, value, is_size)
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
    elseif value == "true" or value == "false" then
        inner = {
            ' <property name="' .. prop .. '">',
            '  <bool>' .. value .. '</bool>',
            ' </property>',
        }
    elseif tonumber(value) then
        inner = {
            ' <property name="' .. prop .. '">',
            '  <number>' .. value .. '</number>',
            ' </property>',
        }
    else
        inner = {
            ' <property name="' .. prop .. '">',
            '  <string>' .. value .. '</string>',
            ' </property>',
        }
    end
    -- 找到已有属性行并替换；否则插到 </widget> 前
    local prop_start, prop_end
    for l = start_line, end_line do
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
        for l = start_line, end_line do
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

return M
