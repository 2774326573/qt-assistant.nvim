-- Qt Assistant - 信号槽事件管理器（对齐 wpf-assistant lua/wpf-assistant/events.lua）
-- 功能：
--   1. 事件管理器：列出 .cpp 的 connect() 与 connectSlotsByName 自动连接（on_*_* 槽）；
--   2. 跳转：connect → 槽函数定义（<leader>Qj）；反向：槽函数 → connect / 控件（<leader>QJ）；
--   3. 检查：槽函数缺失的连接（:QtCheckConnections）；
--   4. 解除：删除 connect 语句，默认保留槽函数实现（:QtDisconnect）。

local M = {}
local api = vim.api

local function warn(s) vim.notify("QtEvents: " .. s, vim.log.levels.WARN) end
local function info(s) vim.notify("QtEvents: " .. s, vim.log.levels.INFO) end

local function read(path)
    if not path then return "" end
    local b = vim.fn.bufnr(path)
    if b >= 0 and api.nvim_buf_is_loaded(b) then
        return table.concat(api.nvim_buf_get_lines(b, 0, -1, false), "\n")
    end
    return table.concat(vim.fn.readfile(path), "\n")
end

local function strip(text)
    return (text:gsub("/%*.-%*/", function(s) return s:gsub("[^\n]", " ") end)
        :gsub('"[^"\n]*"', '""'):gsub("//[^\n]*", ""))
end

local function esc(s)
    return (s:gsub("%W", "%%%0"))
end

--- 收集 .cpp 中的 connect 语句（支持跨行，行号与原始文件对齐）
--- @param source string
--- @return table[]
function M.collect_connects(source)
    local entries = {}
    local lines = vim.split(strip(source), "\n", { plain = true })
    local i = 1
    while i <= #lines do
        local line = lines[i] or ""
        if line:match("%f[%w_]connect%s*%(") then
            local stmt, end_row = line, i
            while not stmt:match("%)%s*;%s*$") and end_row < #lines and end_row - i < 8 do
                end_row = end_row + 1
                stmt = stmt .. " " .. (lines[end_row] or "")
            end
            local expr, sender, receiver, slot =
                stmt:match("connect%s*%(%s*([^,]+)%s*,%s*([^,]+)%s*,%s*([^,]+)%s*,%s*(.-)%s*%)%s*;%s*$")
            if expr then
                local sig = sender:match("::([%w_]+)%s*%)?%s*$") or vim.trim(sender)
                local slot_name = slot:match("::([%w_]+)")
                entries[#entries + 1] = {
                    expr = vim.trim(expr),
                    signal = sig,
                    receiver = vim.trim(receiver),
                    slot = slot_name or "lambda",
                    lambda = slot_name == nil,
                    row = i,
                    end_row = end_row,
                }
            end
            i = end_row + 1
        else
            i = i + 1
        end
    end
    return entries
end

--- connectSlotsByName 自动连接：on_<控件>_<信号> 命名的槽
--- @param source string
--- @param header string
--- @return table[]
function M.collect_auto(source, header)
    local seen, out = {}, {}
    for name in strip(source):gmatch("void%s+(on_[%w_]+)") do
        if not seen[name] then
            seen[name] = true
            local ctrl, sig = name:match("^on_(.+)_([%w_]+)$")
            out[#out + 1] = { expr = ctrl or name, signal = sig or "", slot = name, auto = true, row = nil }
        end
    end
    if header then
        for name in strip(header):gmatch("void%s+(on_[%w_]+)%s*%(") do
            if not seen[name] then
                seen[name] = true
                local ctrl, sig = name:match("^on_(.+)_([%w_]+)$")
                out[#out + 1] = { expr = ctrl or name, signal = sig or "", slot = name, auto = true, row = nil }
            end
        end
    end
    return out
end

local function slot_defined(source, header, slot)
    if header and header:match("void%s+" .. esc(slot) .. "%s*%(") then
        return true
    end
    return source:match("::" .. esc(slot) .. "%s*%(") ~= nil
end

--- 汇总当前视图全部连接（connect + 自动连接），带状态
--- @param file? string
--- @return { ctx: table, entries: table[] }|nil
function M.collect_current(file)
    local current = vim.fs.normalize(file or api.nvim_buf_get_name(0))
    local ext = vim.fn.fnamemodify(current, ":e")
    if not ({ cpp = true, cc = true, cxx = true, h = true, hpp = true, ui = true })[ext] then
        warn("请在 C++ / 头文件 / .ui 中使用")
        return nil
    end
    local cpp = ({ cpp = true, cc = true, cxx = true })[ext] and current
        or current:gsub("%.%a+$", ".cpp")
    if not vim.fn.filereadable(cpp) then
        cpp = vim.fs.find(function(name)
            return name:match("%.cpp$") ~= nil or name:match("%.cc$") ~= nil or name:match("%.cxx$") ~= nil
        end, { path = vim.fs.dirname(current), limit = 50 })[1] or cpp
    end
    local header = current
    if not (header:match("%.h$") or header:match("%.hpp$")) then
        local stem = vim.fn.fnamemodify(current, ":t:r")
        local dir = vim.fs.dirname(current)
        local base = vim.fs.basename(dir):lower()
        local parent = ({ src = true, ui = true, forms = true })[base] and vim.fs.dirname(dir) or dir
        header = current:gsub("%.%a+$", ".h")
        for _, location in ipairs({ dir, vim.fs.joinpath(parent, "include"), parent }) do
            local found
            for _, ext_name in ipairs({ ".h", ".hpp" }) do
                local candidate = vim.fs.joinpath(location, stem .. ext_name)
                if vim.fn.filereadable(candidate) == 1 then
                    found = candidate
                    break
                end
            end
            if found then
                header = found
                break
            end
        end
    end
    local source = read(cpp)
    local htext = vim.fn.filereadable(header) == 1 and read(header) or ""

    local entries = {}
    for _, entry in ipairs(M.collect_connects(source)) do
        entry.kind = "connect"
        entry.exists = entry.lambda or slot_defined(source, htext, entry.slot)
        entries[#entries + 1] = entry
    end
    for _, entry in ipairs(M.collect_auto(source, htext)) do
        entry.kind = "auto"
        entry.exists = slot_defined(source, htext, entry.slot)
        entries[#entries + 1] = entry
    end
    return { ctx = { cpp = cpp, header = header }, entries = entries }
end

--- 跳到槽函数定义（cpp 优先，其次头文件声明）
local function jump_slot(ctx, entry)
    if entry.lambda then
        vim.cmd("edit " .. vim.fn.fnameescape(ctx.cpp))
        api.nvim_win_set_cursor(0, { entry.row or 1, 0 })
        return true
    end
    local source = read(ctx.cpp)
    for i, line in ipairs(vim.split(source, "\n", { plain = true })) do
        if line:match("::" .. esc(entry.slot) .. "%s*%(") then
            vim.cmd("edit " .. vim.fn.fnameescape(ctx.cpp))
            api.nvim_win_set_cursor(0, { i, 0 })
            vim.cmd("normal! zz")
            info(("槽 %s → %s:%d"):format(entry.slot, vim.fs.basename(ctx.cpp), i))
            return true
        end
    end
    if vim.fn.filereadable(ctx.header) then
        for i, line in ipairs(vim.split(read(ctx.header), "\n", { plain = true })) do
            if line:match("void%s+" .. esc(entry.slot) .. "%s*%(") then
                vim.cmd("edit " .. vim.fn.fnameescape(ctx.header))
                api.nvim_win_set_cursor(0, { i, 0 })
                vim.cmd("normal! zz")
                info(("槽声明 %s → %s:%d"):format(entry.slot, vim.fs.basename(ctx.header), i))
                return true
            end
        end
    end
    warn(("槽函数 %s 不存在"):format(entry.slot))
    return false
end

-- 管理器缓冲区状态：bufnr -> { ctx, entries, row_map }
local managers = {}

local function render(bufnr)
    local state = managers[bufnr]
    if not state then return end
    local entries = state.entries
    local w1, w2, w3 = 8, 10, 8
    for _, entry in ipairs(entries) do
        w1 = math.max(w1, #entry.expr)
        w2 = math.max(w2, #entry.signal)
        w3 = math.max(w3, #entry.slot)
    end
    local lines = {
        ("事件管理器 · %s"):format(vim.fs.basename(state.ctx.cpp)),
        "",
        ("%-" .. w1 .. "s  %-" .. w2 .. "s  %-" .. w3 .. "s  状态"):format("控件", "信号", "槽"),
        ("─"):rep(w1 + w2 + w3 + 14),
    }
    local row_map = {}
    local row = #lines
    for index, entry in ipairs(entries) do
        local status = entry.auto and "auto" or (entry.lambda and "lambda" or (entry.exists and "✓" or "✗ 缺失"))
        row = row + 1
        row_map[row] = index
        lines[#lines + 1] = ("%-" .. w1 .. "s  %-" .. w2 .. "s  %-" .. w3 .. "s  %s"):format(
            entry.expr, entry.signal, entry.slot, status)
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = "Enter 跳转槽    a 添加    e 修改    d 解除连接    r 刷新    c 检查    q 关闭"
    api.nvim_buf_set_lines(bufnr, 0, -1, false, lines)
    vim.bo[bufnr].modified = false
    state.row_map = row_map
end

local function entry_at_cursor(bufnr)
    local state = managers[bufnr]
    if not state then return nil end
    local row = api.nvim_win_get_cursor(0)[1]
    local index = state.row_map and state.row_map[row]
    return index and state.entries[index] or nil
end

local function open_manager(ctx, entries)
    local name = "qt-events://" .. vim.fs.basename(ctx.cpp)
    local bufnr = vim.fn.bufnr(name)
    if bufnr < 0 then
        bufnr = api.nvim_create_buf(false, true)
        api.nvim_buf_set_name(bufnr, name)
    end
    vim.bo[bufnr].buftype = "nofile"
    vim.bo[bufnr].bufhidden = "wipe"
    vim.bo[bufnr].swapfile = false
    managers[bufnr] = { ctx = ctx, entries = entries }

    vim.keymap.set("n", "<cr>", function()
        local entry = entry_at_cursor(bufnr)
        if entry then
            vim.cmd("close")
            jump_slot(managers[bufnr].ctx, entry)
        end
    end, { buffer = bufnr, desc = "跳转槽函数" })
    vim.keymap.set("n", "a", function()
        vim.cmd("close")
        require("qt-assistant.core.connections").pick()
    end, { buffer = bufnr, desc = "添加连接" })
    vim.keymap.set("n", "e", function()
        local entry = entry_at_cursor(bufnr)
        if entry then
            vim.cmd("close")
            require("qt-assistant.core.connections").pick(entry.expr)
        end
    end, { buffer = bufnr, desc = "修改连接（重新走向导）" })
    vim.keymap.set("n", "d", function()
        local state = managers[bufnr]
        local entry = entry_at_cursor(bufnr)
        if entry then
            M.disconnect_entry(state.ctx, entry)
            state.entries = M.collect_current(state.ctx.cpp).entries or {}
            render(bufnr)
        end
    end, { buffer = bufnr, desc = "解除连接（保留槽函数）" })
    vim.keymap.set("n", "r", function()
        local state = managers[bufnr]
        local fresh = M.collect_current(state.ctx.cpp)
        if fresh then
            state.entries = fresh.entries
            render(bufnr)
        end
    end, { buffer = bufnr, desc = "刷新列表" })
    vim.keymap.set("n", "c", function()
        vim.cmd("close")
        M.check(managers[bufnr].ctx.cpp)
    end, { buffer = bufnr, desc = "检查连接" })
    vim.keymap.set("n", "q", function()
        vim.cmd("close")
    end, { buffer = bufnr, desc = "关闭事件管理器" })

    render(bufnr)
    for _, win in ipairs(api.nvim_list_wins()) do
        if api.nvim_win_get_buf(win) == bufnr then
            api.nvim_set_current_win(win)
            return
        end
    end
    vim.cmd("split")
    api.nvim_set_current_buf(bufnr)
    vim.cmd("resize " .. math.min(20, math.max(8, #entries + 6)))
    api.nvim_win_set_cursor(0, { 4, 0 })
end

--- 事件管理器入口（:QtEvents / <leader>QS）
function M.show(file)
    local data = M.collect_current(file)
    if not data then
        return false
    end
    if #data.entries == 0 then
        info("当前源文件还没有 connect / 自动连接，按 a 可添加")
    end
    open_manager(data.ctx, data.entries)
    return true
end

--- connect 行 → 槽函数（:QtJumpToSlot / <leader>Qj）
function M.jump_to_slot()
    local current = vim.fs.normalize(api.nvim_buf_get_name(0))
    local data = M.collect_current(current)
    if not data then
        return false
    end
    local row = api.nvim_win_get_cursor(0)[1]
    for _, entry in ipairs(data.entries) do
        if entry.row and row >= entry.row and row <= entry.end_row then
            return jump_slot(data.ctx, entry)
        end
    end
    warn("光标处没有 connect 语句")
    return false
end

--- 槽函数定义 → connect / 控件（:QtLocateControl / <leader>QJ）
function M.locate_control()
    local current = vim.fs.normalize(api.nvim_buf_get_name(0))
    local data = M.collect_current(current)
    if not data then
        return false
    end
    local word = vim.trim(vim.fn.expand("<cword>") or "")
    if word == "" then
        warn("无法确定槽函数名")
        return false
    end
    for _, entry in ipairs(data.entries) do
        if entry.slot == word and entry.row then
            vim.cmd("edit " .. vim.fn.fnameescape(data.ctx.cpp))
            api.nvim_win_set_cursor(0, { entry.row, 0 })
            vim.cmd("normal! zz")
            info(("%s.%s → %s:%d"):format(entry.expr, entry.signal, vim.fs.basename(data.ctx.cpp), entry.row))
            return true
        end
    end
    -- 自动连接：on_<控件>_<信号> → 提示控件名
    local ctrl = word:match("^on_(.+)_")
    if ctrl then
        info(("自动连接槽 %s，控件：%s"):format(word, ctrl))
        return true
    end
    warn(("源文件中没有引用 %s 的 connect"):format(word))
    return false
end

--- 检查连接完整性（:QtCheckConnections）；返回缺失数
local meta_ns
local ignored_dir = { build = true, out = true, node_modules = true, vendor = true, third_party = true }
local function cpp_file(path)
    local ext = path:match("%.([%w]+)$")
    return ({ cpp=true, cc=true, cxx=true, h=true, hpp=true, hh=true, hxx=true })[ext]
end

local function read_cpp_project(file, header)
    local root = require("qt-assistant.core.config").get().project_root
    local function absolute(path) return vim.fs.normalize(vim.fn.fnamemodify(path, ":p")):gsub("/+$", "") end
    file = absolute(file)
    root = absolute(root or vim.fn.getcwd())
    if not vim.startswith(file, root .. "/") then root = vim.fs.dirname(file) end
    local buffers = {}
    for _, b in ipairs(api.nvim_list_bufs()) do
        local name = api.nvim_buf_get_name(b)
        if name ~= "" and api.nvim_buf_is_loaded(b) then buffers[absolute(name)] = b end
    end
    local seen, related, remaining = { [file]=true }, {}, 768
    local bytes_left = 24 * 1024 * 1024
    local function add(path)
        if remaining <= 0 or bytes_left <= 0 then return end
        path = absolute(path)
        if seen[path] then return end
        seen[path] = true
        local b = buffers[path]
        local size = vim.fn.getfsize(path)
        if b or (size >= 0 and size <= 512*1024) then
            remaining = remaining-1
            local ok, content = pcall(read, path)
            if ok and #content <= bytes_left and #content <= 512*1024 then
                related[#related+1] = content
                bytes_left = bytes_left-#content
            end
        end
    end
    if header then add(header) end
    for path in pairs(buffers) do
        if vim.startswith(path, root .. "/") and cpp_file(path) then add(path) end
    end
    local function visit(dir, depth)
        for name, kind in vim.fs.dir(dir) do
            if remaining <= 0 or bytes_left <= 0 then return end
            local path = vim.fs.joinpath(dir, name)
            if kind == "directory" and depth > 0 and not ignored_dir[name:lower()]
                and name:sub(1,1) ~= "." and not name:match("^build[-_]") and not name:match("^cmake%-build") then
                visit(path, depth-1)
            elseif kind == "file" and cpp_file(name) then
                add(path)
            end
        end
    end
    pcall(visit, root, 6)
    return related
end

function M.check_metatypes(file, show_guide, header)
    file = file or api.nvim_buf_get_name(0)
    if file == "" or not cpp_file(file) then
        if show_guide then warn("请从包含 connect 的 C++ 源文件或头文件运行") end
        return 0
    end
    local ok, source = pcall(read, file)
    if not ok then return 0 end
    local meta = require("qt-assistant.core.metatypes")
    local entries = (source:find("QueuedConnection", 1, true)
        and meta.analyze(source, read_cpp_project(file, header))) or {}
    local b = vim.fn.bufnr(file)
    if b < 0 and #entries > 0 then b = vim.fn.bufadd(file) end
    if b >= 0 then
        meta_ns = meta_ns or api.nvim_create_namespace("qt-assistant-metatypes")
        local diagnostics = {}
        for _, entry in ipairs(entries) do
            diagnostics[#diagnostics+1] = { lnum=entry.row-1, col=0, severity=vim.diagnostic.severity.WARN,
                source="Qt Assistant", message=entry.type .. "：排队连接未找到显式元类型注册，运行 :QtCheckMetaTypes 查看指引" }
        end
        vim.diagnostic.set(meta_ns, b, diagnostics)
    end
    if #entries > 0 and show_guide then
        vim.ui.select(entries, {
            prompt="排队连接 · 选择参数查看注册方法",
            format_item=function(entry) return ("L%d · %s · %s"):format(entry.row, entry.signal, entry.type) end,
        }, function(entry)
            if not entry then return end
            local guide = api.nvim_create_buf(false, true)
            api.nvim_buf_set_lines(guide, 0, -1, false, meta.instructions(entry))
            vim.cmd("botright 12split")
            api.nvim_win_set_buf(0, guide)
            vim.bo[guide].bufhidden = "wipe"
            vim.bo[guide].modifiable = false
            vim.keymap.set("n", "q", "<cmd>close<cr>", { buffer=guide, silent=true })
        end)
    elseif #entries > 0 then
        warn(("有 %d 处排队连接需要核对元类型注册，运行 :QtCheckMetaTypes 查看指引"):format(#entries))
    elseif show_guide then
        info("未发现可确认的排队连接元类型注册风险（不代表运行时一定已注册）")
    end
    return #entries
end

function M.check(file)
    local data = M.collect_current(file)
    if not data then
        return -1
    end
    M.check_metatypes(data.ctx.cpp, false, data.ctx.header)
    local missing = {}
    for _, entry in ipairs(data.entries) do
        if not entry.exists and not entry.lambda then
            missing[#missing + 1] = entry
        end
    end
    if #missing == 0 then
        info(("全部 %d 个连接完整 ✓"):format(#data.entries))
        return 0
    end
    info(("发现 %d 个槽函数缺失的连接："):format(#missing))
    vim.ui.select(missing, {
        prompt = "槽函数缺失的连接（回车跳到 connect）：",
        format_item = function(entry)
            return ("%s  %s → %s  ✗"):format(entry.expr, entry.signal, entry.slot)
        end,
    }, function(entry)
        if entry then
            vim.cmd("edit " .. vim.fn.fnameescape(data.ctx.cpp))
            api.nvim_win_set_cursor(0, { entry.row, 0 })
            vim.cmd("normal! zz")
        end
    end)
    return #missing
end

--- 删除一条 connect 语句（保留槽函数实现）
function M.disconnect_entry(ctx, entry)
    if entry.auto or not entry.row then
        return warn("自动连接槽由 connectSlotsByName 管理，请重命名槽函数来解除")
    end
    local buf = vim.fn.bufnr(ctx.cpp)
    if buf < 0 or not api.nvim_buf_is_loaded(buf) then
        buf = vim.fn.bufadd(ctx.cpp)
        vim.fn.bufload(buf)
    end
    api.nvim_buf_set_lines(buf, entry.row - 1, entry.end_row, false, {})
    info(("已解除 %s.%s 连接（保留 %s 实现）"):format(entry.expr, entry.signal, entry.slot))
    return true
end

--- 光标处解除连接（:QtDisconnect）
function M.disconnect()
    local current = vim.fs.normalize(api.nvim_buf_get_name(0))
    local data = M.collect_current(current)
    if not data then
        return false
    end
    local row = api.nvim_win_get_cursor(0)[1]
    for _, entry in ipairs(data.entries) do
        if entry.row and row >= entry.row and row <= entry.end_row then
            return M.disconnect_entry(data.ctx, entry)
        end
    end
    warn("光标处没有 connect 语句")
    return false
end

return M
