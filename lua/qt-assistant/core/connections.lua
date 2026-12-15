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

local function strip(text)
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
local function slot_plan(ctx, item, name)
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
    local decl = {indent .. "private slots:", indent .. "    void " .. name .. "();"}
    local _, start = header:sub(1,tail-#body-1):gsub("\n","")
    for i, line in ipairs(vim.split(body,"\n",{plain=true})) do
        if line:match("^%s*private%s+slots%s*:%s*$") or line:match("^%s*private%s+Q_SLOTS%s*:%s*$") then
            row, decl = start+i, {line:match("^%s*") .. "    void " .. name .. "();"}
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
    local definition = {"", "void " .. item.owner .. "::" .. name .. "()", "{", "    // TODO", "}"}
    return {row=row, decl=decl, finish=finish, definition=definition}
end

local function insert(ctx, item, code, plan)
    local prompt = vim.fs.basename(ctx.cpp) .. ":" .. item.row .. "  " .. code
    if plan then prompt = vim.fs.basename(ctx.h) .. " + " .. plan.definition[2] .. "  |  " .. prompt end
    vim.ui.select({"插入连接", "取消"}, {prompt="4/4 " .. (plan and "新建槽并绑定 · " or "确认绑定 · ") .. prompt}, function(choice)
        if choice ~= "插入连接" then return end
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
        else
            api.nvim_win_set_cursor(0,{item.row+1,#indent + ((code:find("TODO",1,true) or 1)-1)})
        end
    end)
end

local function bind(ctx, item, sig)
    local signal, args = sig:match("^([%w_]+)%((.*)%)$")
    local ref = "&" .. item.class .. "::" .. signal
    if (item.class:match("ComboBox$") and args == "int") or
        (item.class:match("SpinBox$") and signal == "valueChanged") then
        ref = "qOverload<" .. args .. ">(" .. ref .. ")"
    end
    local function connect(slot, create)
        local receiver = slot == "新建 Lambda" and "[this]() { /* TODO */ }" or "&" .. item.owner .. "::" .. slot
        local code = "connect(" .. item.expr .. ", " .. ref .. ", this, " .. receiver .. ");"
        local compact = strip(ctx.source):gsub("%s+", "")
        if compact:find(strip(code):gsub("%s+", ""), 1, true)
            or (item.expr ~= item.name and slot == "on_" .. item.name .. "_" .. signal) then
            return warn("已有相同连接或符合 Qt 自动连接规则")
        end
        local plan = create and slot_plan(ctx,item,slot)
        if not create or plan then insert(ctx,item,code,plan) end
    end
    local choices = slots(ctx.source, ctx.header, item, args)
    table.insert(choices,1,"输入槽函数名 / 自动创建")
    vim.ui.select(choices, {prompt="3/4 槽函数 · " .. item.expr .. " → " .. sig}, function(slot)
        if not slot then return end
        if slot ~= "输入槽函数名 / 自动创建" then return connect(slot,false) end
        local function upper(s) return (s:gsub("^%l",string.upper)) end
        local suggested = "on" .. upper(item.name) .. upper(signal)
        vim.ui.input({prompt="3/4 输入槽函数名（不存在时新建无参槽）",default=suggested}, function(name)
            if not name then return end
            name = vim.trim(name):gsub("%s*%(%s*%)$", "")
            if not name:match("^[%a_][%w_]*$") then return warn("请输入槽函数名，例如 " .. suggested) end
            connect(name,not vim.tbl_contains(choices,name))
        end)
    end)
end


function M.pick(requested)
    local file = vim.fs.normalize(api.nvim_buf_get_name(0))
    local stem = vim.fn.fnamemodify(file, ":t:r")
    local ext = vim.fn.fnamemodify(file, ":e")
    if not ({cpp=true, cc=true, cxx=true, h=true, hpp=true, ui=true})[ext] then
        return warn("请在 C++ 源文件、头文件或 .ui 文件中使用")
    end
    local cpp = ({cpp=true, cc=true, cxx=true})[ext] and file or related(file, "src", stem, {"cpp","cc","cxx"})
    if not cpp then return warn("未找到同名源文件，请打开对应 .cpp") end
    local source = read(cpp)
    local form = source:match('#%s*include%s*[<"]ui_([%w_%-]+)%.h') or stem
    local ui = ext == "ui" and file or related(cpp, "ui", form, {"ui"})
    local h = (ext == "h" or ext == "hpp") and file or related(cpp, "include", stem, {"h","hpp"})
    local ctx = {cpp=cpp, source=source, h=h, header=read(h), ui=ui, xml=read(ui)}
    local items = M.collect(source, ctx.xml)
    if #items == 0 then return warn("未找到可绑定控件，请检查 setupUi(this)、同名 .ui 或 new 控件语句") end
    local function label(i)
        return ("%s  ·  %s  (L%d)"):format(i.expr,i.class,i.row)
    end
    local function choose(item)
        if not item then return end
        local list = vim.split(signals[item.class] or "objectNameChanged(QString)", " ")
        table.insert(list, "手动输入信号名")
        vim.ui.select(list, {prompt="2/4 选择信号 · " .. item.expr}, function(sig)
            if not sig then return end
            if sig ~= "手动输入信号名" then return bind(ctx,item,sig) end
            vim.ui.input({prompt="2/4 非重载信号名（不带括号）"}, function(name)
                if not name then return end
                if not name:match("^[%a_][%w_]*$") then return warn("无效的信号名") end
                bind(ctx,item,name .. "()")
            end)
        end)
    end
    local function match(name)
        if not name then return end
        name = vim.trim(name):gsub("^this%s*%-%>%s*", "")
        local found = {}
        for _, item in ipairs(items) do
            if item.expr == name or item.name == name then table.insert(found,item) end
        end
        if #found == 1 then return choose(found[1]) end
        vim.ui.select(#found == 0 and items or found, {
            prompt=#found == 0 and "1/4 无精确匹配，请选择控件" or "1/4 请选择同名控件",
            format_item=label,
        },choose)
    end
    if requested and requested ~= "" then return match(requested) end
    local options = vim.list_extend({{manual=true}},items)
    vim.ui.select(options, {
        prompt="1/4 输入或选择控件",
        format_item=function(i) return i.manual and "输入控件名…" or label(i) end,
    },function(item)
        if not item then return end
        if not item.manual then return choose(item) end
        local ok, word = pcall(vim.fn.expand,"<cword>")
        local default = ""
        for _, candidate in ipairs(items) do
            if ok and candidate.name == word then default=word; break end
        end
        vim.ui.input({prompt="1/4 控件名（例如 saveButton 或 ui->saveButton）",default=default},match)
    end)
end

return M
