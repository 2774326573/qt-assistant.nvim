-- Qt Designer and C++ connection picker. All edits stay in the source buffer.
local M = {}
local api = vim.api
local function warn(s) vim.notify("QtConnect: " .. s, vim.log.levels.WARN) end
local signals = {}
local function register(types, list)
    for t in types:gmatch("%S+") do signals[t] = list end
end
register("QPushButton QToolButton QRadioButton QCheckBox QCommandLinkButton QAbstractButton",
    "clicked(bool) toggled(bool) pressed() released()")
register("QAction", "triggered(bool) toggled(bool) hovered() changed()")
register("QLineEdit", "textChanged(QString) textEdited(QString) returnPressed() editingFinished() selectionChanged()")
register("QTextEdit QPlainTextEdit QTextBrowser", "textChanged() cursorPositionChanged() selectionChanged()")
register("QComboBox QFontComboBox", "currentIndexChanged(int) currentTextChanged(QString) activated(int) editTextChanged(QString)")
register("QSlider QDial QScrollBar", "valueChanged(int) sliderMoved(int) sliderPressed() sliderReleased()")
register("QSpinBox", "valueChanged(int) editingFinished()")
register("QDoubleSpinBox", "valueChanged(double) editingFinished()")
register("QTabWidget QTabBar", "currentChanged(int) tabCloseRequested(int) tabBarClicked(int)")
register("QStackedWidget QToolBox", "currentChanged(int)")
register("QListWidget", "currentRowChanged(int) currentTextChanged(QString) itemSelectionChanged() itemClicked(QListWidgetItem*)")
register("QTableWidget", "cellClicked(int,int) cellChanged(int,int) itemSelectionChanged()")
register("QTreeWidget", "itemClicked(QTreeWidgetItem*,int) itemChanged(QTreeWidgetItem*,int) itemSelectionChanged()")
register("QListView QTableView QTreeView", "clicked(QModelIndex) doubleClicked(QModelIndex) activated(QModelIndex)")
register("QLabel", "linkActivated(QString) linkHovered(QString)")
register("QDialogButtonBox", "accepted() rejected() helpRequested()")
register("QGroupBox", "clicked(bool) toggled(bool)")
register("QTimer", "timeout()")
register("QDateEdit QTimeEdit QDateTimeEdit", "dateChanged(QDate) timeChanged(QTime) dateTimeChanged(QDateTime)")
register("QProgressBar", "valueChanged(int)")

-- 前向声明：下方辅助函数（parse_class_signals）会在 strip 定义之前引用它
local strip

-- 常用信号的中文描述（向导展示用；未收录的信号只显示签名）
local signal_desc = {}
local function register_desc(pairs_table)
    for sig, desc in pairs(pairs_table) do signal_desc[sig] = desc end
end
register_desc({
    clicked = "单击", pressed = "按下", released = "释放", toggled = "切换状态",
    triggered = "触发", hovered = "悬停", changed = "改变",
    textChanged = "文本变化", textEdited = "文本编辑", returnPressed = "回车",
    editingFinished = "编辑完成", selectionChanged = "选择变化",
    currentIndexChanged = "当前项变化", currentTextChanged = "当前文本变化",
    activated = "激活", editTextChanged = "编辑文本变化",
    valueChanged = "值变化", sliderMoved = "滑块移动", sliderPressed = "滑块按下",
    sliderReleased = "滑块释放", currentChanged = "当前项变化",
    tabCloseRequested = "关闭标签", tabBarClicked = "点击标签",
    currentRowChanged = "当前行变化", itemSelectionChanged = "选择变化",
    itemClicked = "点击条目", cellClicked = "点击单元格", cellChanged = "单元格变化",
    doubleClicked = "双击", linkActivated = "打开链接", linkHovered = "悬停链接",
    accepted = "接受", rejected = "拒绝", helpRequested = "帮助", timeout = "超时",
    dateChanged = "日期变化", timeChanged = "时间变化", dateTimeChanged = "日期时间变化",
    destroyed = "对象销毁", objectNameChanged = "对象名变化",
    itemChanged = "条目变化",
})

local function parse_signal(sig)
    local name, args = sig:match("^([%w_]+)%s*%((.*)%)$")
    return name, args or ""
end

local function format_signal(sig)
    local name, args = parse_signal(sig)
    local desc = signal_desc[name]
    if desc then
        return ("%s(%s)  %s"):format(name, args, desc)
    end
    return sig
end

-- 信号参数 → 默认形参名（带参槽生成用）
local param_names = {
    bool = "checked", int = "value", double = "value", QString = "text",
    QDate = "date", QTime = "time", QDateTime = "dateTime", QModelIndex = "index",
    QListWidgetItem = "item", QTreeWidgetItem = "item", QPoint = "pos", QPointF = "pos",
    QMouseEvent = "event", QKeyEvent = "event", QCloseEvent = "event", QObject = "obj",
}

local function default_params(args)
    local parts, used, index = {}, {}, 0
    for p in (args or ""):gmatch("[^,]+") do
        index = index + 1
        local t = vim.trim(p):gsub("^const%s+", ""):gsub("%s*&$", "")
        t = (t:gsub("%s+", " "))
        local base = t:match("([%w_]+)%s*%*?$") or "arg"
        local name = param_names[base] or base:lower() .. index
        if used[name] then
            name = name .. index
        end
        used[name] = true
        parts[#parts + 1] = t .. " " .. name
    end
    return table.concat(parts, ", ")
end

-- 从头文件解析某个类 signals: 区块的信号列表（自定义控件用）
local function parse_class_signals(text, class)
    local clean = strip(text or "")
    local body = clean:match("class%s+[%w_%s:]-" .. class .. "%f[^%w_].-%b{}")
    if not body then return {} end
    local out, in_signals = {}, false
    for line in body:gmatch("[^\n]+") do
        if line:match("^%s*signals%s*:") or line:match("^%s*Q_SIGNALS%s*:") then
            in_signals = true
        elseif line:match("^%s*public%s*:") or line:match("^%s*protected%s*:") or line:match("^%s*private%s*:")
            or line:match("^%s*public%s+slots%s*:") or line:match("^%s*private%s+slots%s*:") then
            in_signals = false
        elseif in_signals then
            local name, args = line:match("void%s+([%w_]+)%s*%(([^)]*)%)")
            if name then
                out[#out + 1] = name .. "(" .. vim.trim(args) .. ")"
            end
        end
    end
    return out
end

-- 自定义控件信号：优先 .ui <customwidget><header> 提示，其次同名已打开头文件
local function custom_signals(class, ctx)
    local seen, out = {}, {}
    local function add(text)
        for _, sig in ipairs(parse_class_signals(text, class)) do
            if not seen[sig] then
                seen[sig] = true
                out[#out + 1] = sig
            end
        end
    end
    local header_rel = ctx.xml
        and ctx.xml:match("<class>%s*" .. class .. "%s*</class>.-<header>%s*([^<%s]+)%s*</header>")
    if header_rel then
        local root = require("qt-assistant.core.config").get().project_root
        for _, candidate in ipairs({
            header_rel,
            vim.fs.joinpath(root, header_rel),
            vim.fs.joinpath(root, "include", header_rel),
            vim.fs.joinpath(root, "src", header_rel),
        }) do
            if vim.fn.filereadable(candidate) == 1 then
                add(table.concat(vim.fn.readfile(candidate), "\n"))
                break
            end
        end
    end
    for _, buf in ipairs(api.nvim_list_bufs()) do
        if api.nvim_buf_is_loaded(buf) and vim.bo[buf].buftype == "" then
            local name = api.nvim_buf_get_name(buf)
            if vim.fn.fnamemodify(name, ":t") == class .. ".h" or vim.fn.fnamemodify(name, ":t") == class .. ".hpp" then
                add(table.concat(api.nvim_buf_get_lines(buf, 0, -1, false), "\n"))
            end
        end
    end
    return out
end

local function read(path)
    if not path then return "" end
    local b = vim.fn.bufnr(path)
    if b >= 0 and api.nvim_buf_is_loaded(b) then
        return table.concat(api.nvim_buf_get_lines(b, 0, -1, false), "\n")
    end
    return table.concat(vim.fn.readfile(path), "\n")
end

local function related(file, folder, stem, extensions)
    local dir = vim.fs.dirname(file)
    local base = vim.fs.basename(dir):lower()
    local parent = ({src=true, include=true, ui=true, forms=true})[base] and vim.fs.dirname(dir) or dir
    for _, location in ipairs({dir, vim.fs.joinpath(parent, folder), parent, vim.fs.joinpath(parent,"forms")}) do
        for _, ext in ipairs(extensions) do
            local path = vim.fs.joinpath(location, stem .. "." .. ext)
            if vim.fn.filereadable(path) == 1 or vim.fn.bufloaded(path) == 1 then return path end
        end
    end
end

function strip(text)
    return (text:gsub("/%*.-%*/", function(s) return s:gsub("[^\n]", " ") end)
        :gsub('"[^"\n]*"', '""'):gsub("//[^\n]*", ""))
end

function M.collect(source, xml)
    local items, seen = {}, {}
    local owner, depth = nil, 0
    local function add(name, class, expr, row)
        if not name or not class or not name:match("^[%a_][%w_]*$") then return end
        local key = row .. ":" .. expr
        if seen[key] then return end
        seen[key] = true
        table.insert(items, {name=name, class=class, expr=expr, row=row, owner=owner})
    end
    xml = xml:gsub("<!%-%-.-%-%->", "")
    for row, line in ipairs(vim.split(strip(source), "\n", {plain=true})) do
        local cls = line:match("([%w_]+)%s*::%s*[%w_]+%s*%(")
        if cls and (not owner or depth == 0) then owner = cls end
        local _, opens = line:gsub("{", "")
        local _, closes = line:gsub("}", "")
        depth = depth + opens - closes
        if owner and depth > 0 and line:match(";%s*$") then
            local ui, op = line:match("([%w_]+)%s*([%.%->]+)%s*setupUi%s*%(%s*this%s*%)")
            if ui then
                local first = true
                for tag, attrs in xml:gmatch("<([%w_]+)%s+([^>]+)>") do
                    if tag == "widget" or tag == "action" then
                        local name = attrs:match("name%s*=%s*['\"]([%w_]+)")
                        local class = tag == "action" and "QAction" or attrs:match("class%s*=%s*['\"]([%w_]+)")
                        if not first and name then add(name, class, ui .. op .. name, row) end
                        if tag == "widget" then first = false end
                    end
                end
            end
            for name, class in line:gmatch("([%w_]+)%s*=%s*new%s+([%w_]+)") do
                if class:match("^Q") or class:match("Button$") then add(name, class, name, row) end
            end
        end
        if depth == 0 and closes > 0 then owner = nil end
    end
    table.sort(items, function(a,b) return a.expr < b.expr end)
    return items
end

local function slots(source, header, item, args)
    local choices, candidates, counts = {"新建 Lambda"}, {}, {}
    local body = strip(header):match("class%s+[%w_%s]-" .. item.owner .. "%f[^%w_][^;{]*(%b{})")
    local function record(name, params)
        counts[name] = (counts[name] or 0) + 1
        local types = {}
        for p in params:gmatch("[^,]+") do
            local t = vim.trim(p):gsub("^const%s+", ""):match("^([%w_]+%s*%*?)")
            if t and t ~= "void" then table.insert(types, (vim.trim(t):gsub("%s+", ""))) end
        end
        local prefix = table.concat(types, ",")
        if prefix == "" or (args .. ","):sub(1,#prefix+1) == prefix .. "," then
            candidates[name] = true
        end
    end
    if body then
        for name, params in body:gmatch("%f[%a]void%s+([%w_]+)%s*%(([^()]*)%)") do record(name,params) end
    else
        for name, params in strip(source):gmatch("void%s+" .. item.owner .. "::([%w_]+)%s*%(([^()]*)%)") do
            record(name,params)
        end
    end
    for _, name in ipairs(vim.tbl_keys(candidates)) do
        if counts[name] == 1 and name ~= "setupUI" and name ~= "setupUi" then table.insert(choices, name) end
    end
    table.sort(choices, function(a,b) return a < b end)
    return choices
end

local function editable(path)
    local b = vim.fn.bufadd(path)
    vim.fn.bufload(b)
    if not vim.bo[b].modifiable or vim.bo[b].readonly then
        warn("文件只读 " .. path)
        return
    end
    return b
end

-- Place the definition after the enclosing method, inside its namespace.
-- params 为形参串（如 "bool checked"）；nil/空串生成无参槽。
local function slot_plan(ctx, item, name, params)
    if not name:match("^[%a_][%w_]*$") or name == item.owner
        or vim.fn.index(vim.split("alignas alignof and and_eq asm auto bitand bitor bool break case catch char char8_t char16_t char32_t class compl concept const consteval constexpr constinit const_cast continue co_await co_return co_yield decltype default delete do double dynamic_cast else enum explicit export extern false float for friend goto if inline int long mutable namespace new noexcept not not_eq nullptr operator or or_eq private protected public register reinterpret_cast requires return short signed sizeof static static_assert static_cast struct switch template this thread_local throw true try typedef typeid typename union unsigned using virtual void volatile wchar_t while xor xor_eq signals slots emit", " "), name) >= 0 then
        return warn("请输入有效的 C++ 槽函数名")
    end
    local header = strip(ctx.header)
    local body, tail = header:match("class%s+[%w_%s]-" .. item.owner .. "%f[^%w_][^;{]*(%b{})()")
    if not body or not body:find("Q_OBJECT",1,true) then
        return warn("请先在对应头文件中声明带 Q_OBJECT 的类，或选择 Lambda")
    end
    if body:find("%f[%w_]" .. name .. "%f[^%w_]") or strip(ctx.source):find(item.owner .. "::" .. name .. "%s*%(") then
        return warn("该成员已存在，请从列表选择或更换名称")
    end
    local before = header:sub(1,tail-2)
    if not before:match("\n%s*$") then return warn("类结束大括号需单独占一行") end
    local _, row = before:gsub("\n","")
    local indent = before:match("\n([ \t]*)$")
    local signature = "void " .. name .. "(" .. (params or "") .. ");"
    local decl = {indent .. "private slots:", indent .. "    " .. signature}
    local _, start = header:sub(1,tail-#body-1):gsub("\n","")
    for i, line in ipairs(vim.split(body,"\n",{plain=true})) do
        if line:match("^%s*private%s+slots%s*:%s*$") or line:match("^%s*private%s+Q_SLOTS%s*:%s*$") then
            row, decl = start+i, {line:match("^%s*") .. "    " .. signature}
            break
        end
    end
    local lines = vim.split(strip(ctx.source), "\n", {plain=true})
    local first
    for n=item.row,1,-1 do
        if lines[n]:match("%f[%w_]" .. item.owner .. "%s*::%s*[%w_]+%s*%(") then
            first = n
            break
        end
    end
    if not first then return warn("无法定位所属成员函数") end
    local level, finish = 0, nil
    for n=first,#lines do
        local _, opens = lines[n]:gsub("{","")
        local _, closes = lines[n]:gsub("}","")
        level = level + opens - closes
        if n > item.row and level == 0 then finish=n; break end
    end
    if not finish or not lines[finish]:match("^%s*}%s*$") then return warn("无法定位函数结束位置") end
    local definition = {"", "void " .. item.owner .. "::" .. name .. "(" .. (params or "") .. ")", "{", "    // TODO", "}"}
    return {row=row, decl=decl, finish=finish, definition=definition}
end

local function do_insert(ctx, item, code, plan, slot)
    local b = editable(ctx.cpp)
    local h = plan and editable(ctx.h)
    if not b or (plan and not h) then return end
    if api.nvim_get_current_buf() ~= b then vim.cmd("sbuffer " .. b) end
    if read(ctx.cpp) ~= ctx.source or read(ctx.ui) ~= ctx.xml or read(ctx.h) ~= ctx.header then
        return warn("文件已改变，请重新选择")
    end
    local indent = api.nvim_buf_get_lines(b,item.row-1,item.row,false)[1]:match("^%s*")
    if plan then
        vim.bo[h].buflisted = true
        api.nvim_buf_set_lines(h,plan.row,plan.row,true,plan.decl)
        api.nvim_buf_set_lines(b,plan.finish,plan.finish,true,plan.definition)
        vim.cmd("undojoin")
    end
    api.nvim_buf_set_lines(b,item.row,item.row,true,{indent .. code})
    if plan then
        api.nvim_win_set_cursor(0,{plan.finish+5,7})
        vim.notify("槽函数已生成，请保存 " .. vim.fs.basename(ctx.h) .. " 和 " .. vim.fs.basename(ctx.cpp))
    elseif slot and slot ~= "新建 Lambda" and slot ~= "[this]() { /* TODO */ }" then
        -- 已有槽：生成后跳转到槽函数定义
        local lines = api.nvim_buf_get_lines(b,0,-1,false)
        for i, line in ipairs(lines) do
            if line:match("%f[%w_]" .. item.owner .. "%s*::%s*" .. slot .. "%s*%(") then
                api.nvim_win_set_cursor(0,{i,0})
                vim.cmd("normal! zz")
                break
            end
        end
    else
        api.nvim_win_set_cursor(0,{item.row+1,#indent + ((code:find("TODO",1,true) or 1)-1)})
    end
end

-- 差异预览缓冲区；按 q 返回确认界面
local function show_diff(lines, on_done)
    local buf = api.nvim_create_buf(false, true)
    vim.bo[buf].bufhidden = "wipe"
    pcall(vim.bo, buf, "filetype", "diff")
    api.nvim_buf_set_lines(buf, 0, -1, false, lines)
    vim.cmd("split")
    api.nvim_set_current_buf(buf)
    vim.cmd("resize " .. math.max(10, math.min(24, #lines + 2)))
    api.nvim_win_set_cursor(0, {1, 0})
    vim.keymap.set("n", "q", function()
        vim.cmd("close")
        if on_done then on_done() end
    end, {buffer = buf, nowait = true, desc = "返回确认界面"})
end

local function insert(ctx, item, code, plan, back, slot)
    local signal = code:match("&[%w_]+::([%w_]+)") or code:match("qOverload<[^>]+>%(&[%w_]+::([%w_]+)%)") or "?"
    local summary = {
        "控件      " .. item.expr .. "  （" .. item.class .. "）",
        "信号      " .. signal,
    }
    if plan then
        summary[#summary + 1] = "槽函数    " .. plan.definition[2]
    else
        summary[#summary + 1] = "槽        " .. (slot or "[this]() Lambda")
    end
    summary[#summary + 1] = "修改文件"
    summary[#summary + 1] = "  " .. vim.fs.basename(ctx.cpp) .. "  （插入 connect" .. (plan and " + 槽实现" or "") .. "）"
    if plan then
        summary[#summary + 1] = "  " .. vim.fs.basename(ctx.h) .. "  （声明槽）"
    end
    local actions = {
        {k = "ok", l = "确认生成"},
        {k = "diff", l = "查看代码差异"},
        {k = "back", l = "返回上一步"},
        {k = "cancel", l = "取消"},
    }
    local function preview()
        vim.ui.select(actions, {
            prompt = "4/4 确认信号槽\n" .. table.concat(summary, "\n"),
            format_item = function(a) return a.l end,
        }, function(choice)
            if not choice then return end
            if choice.k == "ok" then
                return do_insert(ctx, item, code, plan, slot)
            elseif choice.k == "diff" then
                local diff = {"--- a/" .. vim.fs.basename(ctx.cpp), "+++ b/" .. vim.fs.basename(ctx.cpp)}
                for _, line in ipairs(plan and plan.definition or {}) do
                    diff[#diff + 1] = "+" .. line
                end
                local src_lines = vim.split(ctx.source, "\n", {plain = true})
                local indent = (src_lines[item.row] or ""):match("^%s*") or "    "
                diff[#diff + 1] = "+" .. indent .. code
                if plan then
                    diff[#diff + 1] = ""
                    diff[#diff + 1] = "--- a/" .. vim.fs.basename(ctx.h)
                    diff[#diff + 1] = "+++ b/" .. vim.fs.basename(ctx.h)
                    for _, line in ipairs(plan.decl) do
                        diff[#diff + 1] = "+" .. line
                    end
                end
                show_diff(diff, preview)
            elseif choice.k == "back" and back then
                back()
            end
        end)
    end
    preview()
end

local function bind(ctx, item, sig)
    local signal, args = parse_signal(sig)
    local ref = "&" .. item.class .. "::" .. signal
    -- 重载信号（同名多签名）或已知重载组合 → qOverload
    local overloads = item.overloads or {}
    if (overloads[signal] or 0) > 1 and args ~= ""
        or (item.class:match("ComboBox$") and args == "int")
        or (item.class:match("SpinBox$") and signal == "valueChanged") then
        ref = "qOverload<" .. args .. ">(" .. ref .. ")"
    end
    local open_select
    local function connect(slot, create, params)
        local lambda = slot == nil
        local receiver = lambda and "[this]() { /* TODO */ }" or "&" .. item.owner .. "::" .. slot
        local code = "connect(" .. item.expr .. ", " .. ref .. ", this, " .. receiver .. ");"
        local compact = strip(ctx.source):gsub("%s+", "")
        if compact:find(strip(code):gsub("%s+", ""), 1, true)
            or (not lambda and item.expr ~= item.name and slot == "on_" .. item.name .. "_" .. signal) then
            return warn("已有相同连接或符合 Qt 自动连接规则")
        end
        local plan = create and slot_plan(ctx,item,slot,params)
        if not create or plan then
            insert(ctx,item,code,plan,open_select,lambda and "新建 Lambda" or slot)
        end
    end
    local function upper(s) return (s:gsub("^%l",string.upper)) end
    local suggested = "on" .. upper(item.name or "Action") .. upper(signal)
    local choices = slots(ctx.source, ctx.header, item, args)
    local options = {}
    if args ~= "" then
        options[#options + 1] = {k = "create_args", l = "自动创建带参槽  " .. suggested .. "(" .. default_params(args) .. ")"}
    end
    options[#options + 1] = {k = "create", l = "自动创建无参槽  " .. suggested .. "()"}
    options[#options + 1] = {k = "manual", l = "输入自定义槽函数名…"}
    options[#options + 1] = {k = "lambda", l = "新建 Lambda"}
    for _, name in ipairs(choices) do
        options[#options + 1] = {k = "existing", slot = name, l = name}
    end
    open_select = function()
        vim.ui.select(options, {
            prompt = "3/4 槽函数 · " .. item.expr .. " → " .. sig,
            format_item = function(o) return o.l end,
        }, function(sel)
            if not sel then return end
            if sel.k == "lambda" then return connect(nil, false) end
            if sel.k == "existing" then return connect(sel.slot, false) end
            local want_params = sel.k == "create_args"
            vim.ui.input({
                prompt = "3/4 输入槽函数名（不存在时新建" .. (want_params and "带参" or "无参") .. "槽）",
                default = suggested,
            }, function(name)
                if not name then return end
                name = vim.trim(name):gsub("%s*%(%s*%)$", "")
                if not name:match("^[%a_][%w_]*$") then return warn("请输入槽函数名，例如 " .. suggested) end
                local exists = vim.tbl_contains(choices, name)
                connect(name, not exists, want_params and default_params(args) or "")
            end)
        end)
    end
    open_select()
end


-- 解析当前文件的绑定上下文与可绑定控件（pick / connect_control 共用）
local function build_session(file, allow_form_only)
    local stem = vim.fn.fnamemodify(file, ":t:r")
    local ext = vim.fn.fnamemodify(file, ":e")
    if not ({cpp=true, cc=true, cxx=true, h=true, hpp=true, ui=true})[ext] then
        warn("请在 C++ 源文件、头文件或 .ui 文件中使用")
        return nil
    end
    local cpp = ({cpp=true, cc=true, cxx=true})[ext] and file or related(file, "src", stem, {"cpp","cc","cxx"})
    if not cpp and allow_form_only and ext == "ui" then
        return { ui=file, xml=read(file), source="", header="" }, {}
    end
    if not cpp then warn("未找到同名源文件，请打开对应 .cpp") return nil end
    local source = read(cpp)
    local form = source:match('#%s*include%s*[<"]ui_([%w_%-]+)%.h') or stem
    local ui = ext == "ui" and file or related(cpp, "ui", form, {"ui"})
    local h = (ext == "h" or ext == "hpp") and file or related(cpp, "include", stem, {"h","hpp"})
    local ctx = {cpp=cpp, source=source, h=h, header=read(h), ui=ui, xml=read(ui)}
    return ctx, M.collect(source, ctx.xml)
end

-- 信号选择（pick 与 connect_control 共用的第 2 步）
local function choose_signal(ctx, item)
    if not item then return end
    local known = signals[item.class]
    local list
    if known then
        list = vim.split(known, " ")
    else
        -- 自定义控件：扫描 .ui <customwidget><header> 与同名已打开头文件的 signals: 区块
        list = custom_signals(item.class, ctx)
        if #list == 0 then list = { "objectNameChanged(QString)" } end
    end
    -- 记录同名多签名（重载信号），bind() 据此使用 qOverload
    local overloads = {}
    for _, sig in ipairs(list) do
        local name = parse_signal(sig)
        overloads[name] = (overloads[name] or 0) + 1
    end
    item.overloads = overloads
    local options = {}
    for _, sig in ipairs(list) do
        options[#options + 1] = { sig = sig, l = format_signal(sig) }
    end
    options[#options + 1] = { manual = true, l = "自定义信号 / 手动输入…" }
    vim.ui.select(options, {
        prompt = "2/4 选择信号 · " .. item.expr .. (known and "" or "  （自定义控件）"),
        format_item = function(o) return o.l end,
    }, function(sel)
        if not sel then return end
        if not sel.manual then return bind(ctx,item,sel.sig) end
        vim.ui.input({prompt="2/4 非重载信号名（不带括号）"}, function(name)
            if not name then return end
            if not name:match("^[%a_][%w_]*$") then return warn("无效的信号名") end
            bind(ctx,item,name .. "()")
        end)
    end)
end

function M.pick(requested)
    local file = vim.fs.normalize(api.nvim_buf_get_name(0))
    local ctx, items = build_session(file)
    if not ctx then return end
    if #items == 0 then return warn("未找到可绑定控件，请检查 setupUi(this)、同名 .ui 或 new 控件语句") end
    local function label(i)
        return ("%s  ·  %s  (L%d)"):format(i.expr,i.class,i.row)
    end
    local function match(name)
        if not name then return end
        name = vim.trim(name):gsub("^this%s*%-%>%s*", "")
        local found = {}
        for _, item in ipairs(items) do
            if item.expr == name or item.name == name then table.insert(found,item) end
        end
        if #found == 1 then return choose_signal(ctx, found[1]) end
        vim.ui.select(#found == 0 and items or found, {
            prompt=#found == 0 and "1/4 无精确匹配，请选择控件" or "1/4 请选择同名控件",
            format_item=label,
        },function(item) choose_signal(ctx, item) end)
    end
    if requested and requested ~= "" then return match(requested) end
    local options = vim.list_extend({{manual=true}},items)
    vim.ui.select(options, {
        prompt="1/4 输入或选择控件",
        format_item=function(i) return i.manual and "输入控件名…" or label(i) end,
    },function(item)
        if not item then return end
        if not item.manual then return choose_signal(ctx, item) end
        local ok, word = pcall(vim.fn.expand,"<cword>")
        local default = ""
        for _, candidate in ipairs(items) do
            if ok and candidate.name == word then default=word; break end
        end
        vim.ui.input({prompt="1/4 控件名（例如 saveButton 或 ui->saveButton）",default=default},match)
    end)
end

--- 供控件插入向导复用：按控件名（ui->saveButton / saveButton）直接进入信号→槽流程
function M.connect_control(expr)
    local file = vim.fs.normalize(api.nvim_buf_get_name(0))
    local ctx, items = build_session(file)
    if not ctx then return false end
    local found = {}
    for _, item in ipairs(items) do
        if item.expr == expr or item.name == expr then table.insert(found, item) end
    end
    if #found == 0 then
        warn("未找到控件 " .. expr .. "，请用 :QtConnect 手动选择")
        return false
    end
    if #found == 1 then
        choose_signal(ctx, found[1])
        return true
    end
    vim.ui.select(found, {
        prompt = "选择同名控件",
        format_item = function(i) return ("%s  ·  %s  (L%d)"):format(i.expr, i.class, i.row) end,
    }, function(item)
        if item then choose_signal(ctx, item) end
    end)
    return true
end

-- 供事件管理器与测试使用
M.default_params = default_params
M.parse_class_signals = parse_class_signals
M.format_signal = format_signal
M.session = build_session

return M
