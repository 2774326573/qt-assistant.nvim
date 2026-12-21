-- Session-only display overrides. Never pass these values to a source editor.
local M = {}
local api = vim.api
local session = {}

local function identity(path, n)
    local names = {}
    while n do
        names[#names+1] = table.concat({n.kind, n.display_name or n.name or "", n.start_line or 0}, ":")
        n = n.parent
    end
    return path .. "\0" .. table.concat(names, "\0")
end

local function refresh(n)
    local state = session[n.preview_id]
    n.preview_props, n.preview_text = nil, nil
    if not state then return end
    local props = vim.tbl_extend("force", {}, n.props)
    for key, expr in pairs(n.bindings or {}) do
        if state.variables[expr] ~= nil then
            props[key] = state.variables[expr]
            if key == "text" then n.preview_text = true end
        end
    end
    for key, value in pairs(state.edits) do
        props[key] = value
        if key == "text" then n.preview_text = true end
    end
    n.preview_props = props
end

function M.bind(tree, ctx)
    if not ctx.cpp then return end
    local path = vim.fs.normalize(vim.fn.fnamemodify(ctx.cpp, ":p"))
    if vim.fn.has("win32") == 1 then path = path:lower() end
    for _, n in ipairs(tree) do
        if n.element == "cpp" and (n.instance or n.bindings) then
            n.preview_id = identity(path, n)
            refresh(n)
        end
    end
end

function M.snapshot(n)
    return n.preview_id and session[n.preview_id] or {}
end

function M.reset(n)
    if n.preview_id then
        session[n.preview_id] = nil
        refresh(n)
    end
end

function M.set(n, key, value, variable)
    if not n.preview_id then return end
    local state = session[n.preview_id] or {variables={}, edits={}}
    if variable then
        local expr = (n.bindings or {})[key]
        if not expr then return end
        state.variables[expr] = value
        if value ~= nil then state.edits[key] = nil end
    elseif n.instance then
        state.edits[key] = value
    end
    if next(state.edits) or next(state.variables) then
        session[n.preview_id] = state
    else
        session[n.preview_id] = nil
    end
    refresh(n)
end

local function notify(msg)
    vim.notify("Qt 预览 · " .. msg, vim.log.levels.INFO)
end

local function input(n, key, variable, update)
    local expr = variable and n.bindings[key]
    local state = session[n.preview_id]
    local default = (n.preview_props or n.props)[key] or ""
    if expr then
        default = state and state.variables[expr] or ""
    elseif (n.bindings or {})[key] and not (state and state.edits[key]) then
        default = state and state.variables[n.bindings[key]] or ""
    end
    local prompt = (expr and ("模拟 " .. expr) or ("预览 " .. key)) .. " = "
    vim.ui.input({prompt=prompt, default=tostring(default)}, function(value)
        if value == nil then return end
        if value:find("[\r\n%z]") then return notify("请输入单行值") end
        local def = require("qt-assistant.core.widget_properties").schema(n.base_kind or n.kind)[key]
        if def and def.type == "bool" and value ~= "true" and value ~= "false" then
            return notify("布尔属性请使用 true 或 false")
        end
        M.set(n, key, value, variable)
        update()
    end)
end

function M.action(n, key, update)
    if not n or not n.preview_id then return notify("请选择循环实例或动态控件") end
    if key == "R" then
        M.reset(n)
        return update()
    end
    if key == "t" then
        if not n.instance then return notify("单独修改文本仅适用于已展开的循环实例") end
        return input(n, "text", false, update)
    end
    local keys = vim.fn.sort(vim.tbl_keys(n.bindings or {}))
    if #keys == 0 then return notify("未识别到动态属性，可用 e 编辑实例预览") end
    if n.bindings.text then return input(n, "text", true, update) end
    if #keys == 1 then return input(n, keys[1], true, update) end
    vim.ui.select(keys, {prompt="选择模拟的属性", format_item=function(k)
        return k .. " ← " .. n.bindings[k]
    end}, function(k) if k then input(n, k, true, update) end end)
end

function M.inspect(n, update)
    local buf = api.nvim_create_buf(false,true)
    vim.bo[buf].bufhidden = "wipe"
    vim.bo[buf].filetype = "qt_instance_preview"
    local width = math.max(1,math.min(92,vim.o.columns-4))
    local height = math.max(1,math.min(20,vim.o.lines-5))
    local win = api.nvim_open_win(buf,true,{
        relative="editor",style="minimal",border="rounded",width=width,height=height,
        row=math.max(0,math.floor((vim.o.lines-height)/2)-1),
        col=math.max(0,math.floor((vim.o.columns-width)/2)-1),
    })
    vim.wo[win].wrap = true
    local rows = {}
    local function draw()
        if not api.nvim_win_is_valid(win) then return end
        local lines = {
            (n.display_name or n.name or n.kind) .. " · " .. n.kind .. " · 仅本次会话预览",
            "回车 编辑   t 文本   a 添加属性   V 模拟当前变量   d 还原属性   R 全部还原   q 关闭",
            "",
        }
        rows = {}
        local props = n.preview_props or n.props
        local keys = vim.fn.sort(vim.tbl_keys(props))
        if props.text then
            table.remove(keys, vim.fn.index(keys, "text")+1)
            table.insert(keys, 1, "text")
        end
        for _, k in ipairs(keys) do
            local expr = (n.bindings or {})[k]
            local value = tostring(props[k]):gsub("[%c]", " ")
            local source = expr and not value:find(expr,1,true) and ("  ← " .. expr) or ""
            lines[#lines+1] = k .. " = " .. value .. source
            rows[#lines] = k
        end
        if #lines == 3 then lines[4] = "按 a 添加预览属性" end
        vim.bo[buf].modifiable = true
        api.nvim_buf_set_lines(buf,0,-1,false,lines)
        vim.bo[buf].modifiable = false
    end
    local function changed()
        update()
        draw()
    end
    local function map(key, fn)
        vim.keymap.set("n",key,fn,{buffer=buf,nowait=true,silent=true})
    end
    local function row() return rows[api.nvim_win_get_cursor(win)[1]] end
    map("<CR>", function() if row() then input(n,row(),false,changed) end end)
    map("a", function()
        local schema = require("qt-assistant.core.widget_properties").schema(n.base_kind or n.kind)
        vim.ui.select(vim.fn.sort(vim.tbl_keys(schema)), {prompt="添加预览属性"}, function(k)
            if k then input(n,k,false,changed) end
        end)
    end)
    map("V", function()
        local k = row()
        if k and (n.bindings or {})[k] then return input(n,k,true,changed) end
        M.action(n,"V",changed)
    end)
    map("t", function() M.action(n,"t",changed) end)
    map("R", function() M.action(n,"R",changed) end)
    map("d", function()
        local k = row()
        if not k then return end
        M.set(n,k,nil,false)
        M.set(n,k,nil,true)
        changed()
    end)
    local function close() api.nvim_win_close(win,true) end
    map("q",close)
    map("<Esc>",close)
    draw()
    api.nvim_win_set_cursor(win,{4,0})
end

return M
