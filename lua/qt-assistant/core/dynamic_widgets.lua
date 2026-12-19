local M = {}
local api = vim.api
local function warn(msg)
    vim.notify("QtWidgets: " .. msg, vim.log.levels.WARN)
end

-- Each picker resumes the wizard once. Cancelling abandons the pending coroutine.
local function ask(start)
    local co = coroutine.running()
    start(function(value)
        if value == nil then
            return
        end
        vim.schedule(function()
            local ok, err = coroutine.resume(co, value)
            if not ok then
                warn(err)
            end
        end)
    end)
    return coroutine.yield()
end

local function pick(prompt, items)
    if #items == 0 then
        error("没有可选项，请先创建对应控件", 0)
    end
    return ask(function(cb)
        vim.ui.select(items, {
            prompt = prompt,
            format_item = function(x)
                return x.label
            end,
        }, cb)
    end)
end

local function input(prompt, default, pattern)
    local s = vim.trim(ask(function(cb)
        vim.ui.input({ prompt = prompt, default = default }, cb)
    end))
    if s == "" or s:find("[%c]") or (pattern and not s:match(pattern)) then
        error("输入格式无效", 0)
    end
    return s
end

local function literal(s)
    return 'QStringLiteral("' .. s:gsub("\\", "\\\\"):gsub('"', '\\"') .. '")'
end

local layouts =
    { QVBoxLayout = true, QHBoxLayout = true, QGridLayout = true, QFormLayout = true, QStackedLayout = true }
local pages = { QStackedWidget = true, QTabWidget = true }
local id = "^[%a_][%w_]*$"
local function analyze(ctx)
    local tree = require("qt-assistant.core.widgets").collect_tree(ctx.xml or "")
    local lines = vim.split(ctx.source, "\n", { plain = true })
    local row, inline
    for i, line in ipairs(lines) do
        local tail = line:match("setupUi%s*%(%s*this%s*%)%s*;%s*(.*)$")
        if tail and not line:match("^%s*/") and (tail == "" or tail == "}" or tail:match("^//")) then
            if row then
                error("找到多个 setupUi，请在单一窗体源文件操作", 0)
            end
            row, inline = i, tail == "}"
        end
    end
    local targets, widgets, signals, names = {}, {}, {}, {}
    local function add(list, item)
        table.insert(list, item)
    end
    for i, node in ipairs(tree) do
        local k, n = node.kind, node.name
        if n and n:match(id) then
            names[n] = true
            local item = { name = n, kind = k, label = node.path .. " (" .. k .. ")" }
            if layouts[k] or pages[k] or k == "QWidget" or k == "QDialog" or k == "QGroupBox" then
                item.root = i == 1
                add(targets, item)
            end
            if i > 1 and node.element == "widget" then
                if not (tree[1].kind == "QMainWindow" and node.depth == 1) then
                    add(widgets, item)
                end
                local signal = ({
                    QPushButton = "clicked",
                    QToolButton = "clicked",
                    QCheckBox = "toggled",
                    QRadioButton = "clicked",
                    QLineEdit = "returnPressed",
                    QListWidget = "currentRowChanged",
                    QSlider = "valueChanged",
                    QTabWidget = "currentChanged",
                    QStackedWidget = "currentChanged",
                })[k]
                if signal then
                    add(
                        signals,
                        { label = n .. " → " .. signal, kind = k, name = n, signal = signal, page = pages[k] }
                    )
                end
            end
        end
    end
    if not row then
        targets = {}
        for _, item in ipairs(require("qt-assistant.core.connections").collect(ctx.source, "")) do
            if layouts[item.class] or pages[item.class] then
                add(
                    targets,
                    {
                        name = item.name,
                        kind = item.class,
                        expr = item.expr,
                        row = item.row,
                        label = item.expr .. " (" .. item.class .. " · " .. item.row .. ")",
                    }
                )
            end
        end
    end
    for i, line in ipairs(lines) do
        local n = line:match("^%s*// QtAssistant dynamic: ([%w_]+)$")
        if n then
            names[n] = true
            add(widgets, { name = n, dynamic = true, label = n .. " (动态)", anchor = i })
        end
    end
    return { row = row, inline = inline, lines = lines, targets = targets, widgets = widgets, signals = signals, names = names }
end

local function generate(ctx, model, s)
    local lines = vim.deepcopy(model.lines)
    local target = s.target
    local row = target.row or model.row
    if not row and target.anchor then
        row = target.anchor - 1
    end
    if not row then
        error("无法定位初始化位置，请在 setupUi(this) 或已创建布局的源文件中操作", 0)
    end
    local indent = lines[row]:match("^%s*")
    if model.inline then
        lines[row] = lines[row]:gsub("%s*}%s*$", "")
        table.insert(lines, row + 1, indent .. "}")
        indent = indent .. "    "
    end
    while lines[row + 1] and lines[row + 1]:match("^%s*// QtAssistant dynamic:") do
        repeat
            row = row + 1
        until not lines[row] or lines[row]:match("^%s*// QtAssistant end$")
        if not lines[row] then
            error("动态代码块不完整", 0)
        end
    end
    local headers, body = {}, {}
    local function include(header)
        local h = "#include " .. header
        if not ctx.source:find(h, 1, true) and not vim.tbl_contains(headers, h) then
            table.insert(headers, h)
        end
    end
    local depth = 0
    local function emit(text)
        table.insert(body, indent .. string.rep("    ", depth) .. text)
    end
    local function begin(text)
        emit(text .. "{")
        depth = depth + 1
    end
    local function close(text)
        depth = depth - 1
        emit("}" .. (text or ""))
    end
    local function lookup(k, n)
        return "this->findChild<" .. k .. " *>(" .. literal(n) .. ")"
    end
    include("<QWidget>")
    include("<QLayout>")
    include("<QStackedWidget>")
    include("<QTabWidget>")
    emit("// QtAssistant dynamic: " .. (s.name or "-"))
    begin("")
    local capture = "this"
    if target.expr then
        include("<QPointer>")
        include("<" .. target.kind .. ">")
        emit("QPointer<" .. target.kind .. "> destination(" .. target.expr .. ");")
        capture = capture .. ", destination"
    end
    begin("auto applyWidget = [" .. capture .. "]() ")
    local change = s.op ~= "add"
    if s.name then
        begin("if (auto *existing = " .. lookup("QWidget", s.name) .. ") ")
        begin("if (auto *stack = qobject_cast<QStackedWidget *>(existing->parentWidget())) ")
        emit("auto *tabs = qobject_cast<QTabWidget *>(stack->parentWidget());")
        emit("if (tabs && tabs->indexOf(existing) >= 0) tabs->setCurrentWidget(existing);")
        emit("else stack->setCurrentWidget(existing);")
        close()
        emit("return;")
        close()
    end
    if change then
        emit("auto *oldWidget = " .. lookup("QWidget", target.name) .. ";")
        emit("if (!oldWidget || !oldWidget->parentWidget()) return;")
        emit("auto *host = oldWidget->parentWidget();")
        emit("auto *stack = qobject_cast<QStackedWidget *>(host);")
        emit("auto *tabs = qobject_cast<QTabWidget *>(host->parentWidget());")
        emit("if (tabs && tabs->indexOf(oldWidget) < 0) tabs = nullptr;")
        emit("auto *layout = host->layout();")
        if s.op == "replace" then
            emit("if (!tabs && !stack && !layout) return;")
        end
    elseif target.expr then
        emit("if (!destination) return;")
        emit("auto *container = destination.data();")
    elseif target.root then
        emit("auto *container = this;")
    else
        local k = layouts[target.kind] and "QLayout" or pages[target.kind] and target.kind or "QWidget"
        emit("auto *container = " .. lookup(k, target.name) .. ";")
        emit("if (!container) return;")
    end
    if not change and not layouts[target.kind] and not pages[target.kind] then
        include("<QVBoxLayout>")
        emit("auto *layout = container->layout();")
        emit("if (!layout) layout = new QVBoxLayout(container);")
    end
    if s.op ~= "remove" then
        if s.file then
            include("<QtUiTools/QUiLoader>")
            include("<QFile>")
            include("<QDebug>")
            emit("QFile form(" .. literal(s.file) .. ");")
            emit("if (!form.open(QIODevice::ReadOnly)) { qWarning() << form.errorString(); return; }")
            emit("QUiLoader loader;")
            emit("auto *created = loader.load(&form, this);")
            emit("if (!created) { qWarning() << loader.errorString(); return; }")
        else
            include(s.header and ('"' .. s.header .. '"') or ("<" .. s.kind .. ">"))
            emit("auto *created = new " .. s.kind .. "(this);")
        end
        emit("created->setObjectName(" .. literal(s.name) .. ");")
    end
    if change then
        local replace = s.op == "replace"
        begin("if (tabs) ")
        emit("const int index = tabs->indexOf(oldWidget);")
        if replace then
            emit("const auto title = tabs->tabText(index);")
        end
        emit("tabs->removeTab(index);")
        if replace then
            emit("tabs->insertTab(index, created, title);")
            emit("tabs->setCurrentWidget(created);")
        end
        close()
        begin("else if (stack) ")
        if replace then
            emit("const int index = stack->indexOf(oldWidget);")
        end
        emit("stack->removeWidget(oldWidget);")
        if replace then
            emit("stack->insertWidget(index, created);")
            emit("stack->setCurrentWidget(created);")
        end
        close()
        begin("else ")
        if replace then
            emit("auto *item = layout->replaceWidget(oldWidget, created);")
            emit("if (!item) { delete created; return; }")
            emit("delete item;")
        else
            emit("if (layout) layout->removeWidget(oldWidget);")
        end
        close()
        emit("oldWidget->hide();")
        if target.dynamic then
            emit("oldWidget->setObjectName(QString());")
            emit("oldWidget->deleteLater();")
        end
    elseif pages[target.kind] then
        emit(
            target.kind == "QTabWidget" and ("container->addTab(created, " .. literal(s.name) .. ");")
                or "container->addWidget(created);"
        )
        emit("container->setCurrentWidget(created);")
    elseif layouts[target.kind] then
        emit("static_cast<QLayout *>(container)->addWidget(created);")
    else
        emit("layout->addWidget(created);")
    end
    close(";")
    local t = s.trigger
    if t.signal then
        local sender = "this"
        if t.name then
            include("<" .. t.kind .. ">")
            begin("if (auto *senderWidget = " .. lookup(t.kind, t.name) .. ") ")
            sender = "senderWidget"
        end
        local connect = "connect(" .. sender .. ", &" .. t.kind .. "::" .. t.signal .. ", this, "
        if t.page then
            emit(connect .. "[applyWidget](int index) { if (index == " .. t.index .. ") applyWidget(); });")
        else
            emit(connect .. "applyWidget);")
        end
        if t.name then
            close()
        end
    else
        emit("applyWidget();")
    end
    close()
    emit("// QtAssistant end")
    for i, line in ipairs(body) do
        table.insert(lines, row + i, line)
    end
    for i, h in ipairs(headers) do
        table.insert(lines, i, h)
    end
    return lines, row + #headers + 1
end

local function preview(ctx, lines, row, loader)
    local buf = vim.fn.bufadd(ctx.cpp)
    vim.fn.bufload(buf)
    local function current()
        return table.concat(api.nvim_buf_get_lines(buf, 0, -1, false), "\n")
    end
    local after = table.concat(lines, "\n")
    local diff = (vim.text and vim.text.diff or vim.diff)(ctx.source .. "\n", after .. "\n", { ctxlen = 2 })
    local header = { "y 确认写入缓冲区    q / Esc 取消    " .. vim.fs.basename(ctx.cpp) }
    if loader then
        table.insert(header, "需链接 Qt UiTools，运行时需能读取 .ui 文件。")
    end
    vim.list_extend(header, vim.split(diff, "\n", { plain = true }))
    vim.cmd("botright new")
    local p = api.nvim_get_current_buf()
    vim.bo[p].buftype, vim.bo[p].bufhidden, vim.bo[p].swapfile = "nofile", "wipe", false
    api.nvim_buf_set_lines(p, 0, -1, false, header)
    vim.bo[p].filetype, vim.bo[p].modifiable = "diff", false
    for _, key in ipairs({ "q", "<Esc>" }) do
        vim.keymap.set("n", key, "<cmd>close<cr>", { buffer = p })
    end
    vim.keymap.set("n", "y", function()
        local fresh = ctx.ui and require("qt-assistant.core.connections").session(ctx.cpp)
        if
            not api.nvim_buf_is_loaded(buf)
            or current() ~= ctx.source
            or (ctx.ui and (not fresh or fresh.xml ~= ctx.xml))
        then
            return warn("源文件或窗体已变化，请重新生成")
        end
        if not vim.bo[buf].modifiable or vim.bo[buf].readonly then
            return warn("源文件只读")
        end
        vim.bo[buf].buflisted = true
        vim.cmd("close")
        if api.nvim_get_current_buf() ~= buf then
            vim.cmd("sbuffer " .. buf)
        end
        api.nvim_buf_set_lines(buf, 0, -1, false, lines)
        api.nvim_win_set_cursor(0, { row, 0 })
        vim.notify("QtWidgets: 已生成动态控件代码，请检查后保存")
    end, { buffer = p })
end

local function wizard(ctx, catalog, custom, mode, selected)
    local m = analyze(ctx)
    local s = { op = "add" }
    if not m.row and #m.targets == 0 then
        return warn("未找到 setupUi(this) 或 C++ 布局，请先创建布局")
    end
    if mode == "manage" then
        s.op = pick("动态管理 · 生成运行时代码", {
            { op = "add", label = "创建或延迟加载" },
            { op = "replace", label = "替换已有控件" },
            { op = "remove", label = "移除控件（Designer 控件仅隐藏并移出布局）" },
        }).op
        if s.op ~= "add" then
            for i, w in ipairs(m.widgets) do
                if selected and selected.name == w.name then
                    table.insert(m.widgets, 1, table.remove(m.widgets, i))
                    break
                end
            end
            s.target = pick("选择要操作的控件", m.widgets)
        end
    end
    if s.op ~= "remove" then
        local kinds = {}
        if mode ~= "loader" then
            for _, item in ipairs(catalog) do
                table.insert(kinds, { kind = item.kind, label = item.kind .. " · " .. item.label })
            end
            for _, item in ipairs(custom) do
                table.insert(kinds, { kind = item.kind, label = item.label, custom = true })
            end
            table.insert(kinds, { custom = true, label = "自定义 QWidget 子类…" })
            table.insert(kinds, { file = true, label = "外部 .ui 文件（需链接 UiTools）" })
        end
        local k = mode == "loader" and { file = true } or pick("搜索控件或页面类型", kinds)
        if k.file then
            s.file = input("运行时 .ui 路径（支持 :/ 资源路径）", nil, "%.ui$")
        else
            s.kind = k.kind or input("自定义类名（构造函数需接受 QWidget *）", nil, id)
            if k.custom then
                s.header = input("头文件路径", s.kind:lower() .. ".h", "^[%w_./%-]+$")
            end
        end
        local default, i = "dynamicWidget", 1
        while m.names[default] do
            i = i + 1
            default = "dynamicWidget" .. i
        end
        s.name = input("唯一 objectName", default, id)
        if m.names[s.name] then
            error("该 objectName 已存在", 0)
        end
        if s.op == "add" then
            s.target = pick("选择布局、容器或页面栈（空容器自动创建垂直布局）", m.targets)
        end
    end
    local options = { { label = "初始化时执行" } }
    vim.list_extend(options, m.signals)
    table.insert(options, { label = "当前窗口的自定义信号…", custom = true })
    s.trigger = pick("执行时机 · 按钮点击、控件信号或页面切换", options)
    if s.trigger.page then
        s.trigger.index = tonumber(input("触发页面序号（从 0 开始）", "0", "^%d+$"))
    elseif s.trigger.custom then
        s.trigger.kind = input("窗口类名", ctx.source:match("([%w_]+)::[%w_]+%s*%("), id)
        s.trigger.signal = input("信号名（无重载，不含括号）", nil, id)
    end
    local lines, row = generate(ctx, m, s)
    preview(ctx, lines, row, s.file)
end

function M.open(...)
    local ok, err = coroutine.resume(coroutine.create(wizard), ...)
    if not ok then
        warn(err)
    end
end

M.analyze, M.generate = analyze, generate
return M
