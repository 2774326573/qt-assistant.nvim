-- Send declarative widget data over anonymous pipes, never project source.
local M = {}
local api = vim.api
local simulation = require("qt-assistant.core.widget_simulation")
local script = vim.fs.dirname(vim.fn.fnamemodify(debug.getinfo(1,"S").source:sub(2),":p")) .. "/widget_window.py"
local active, python

local function interpreter()
    if python then return python end
    for _, cmd in ipairs({"py", "python3", "python"}) do
        local exe = vim.fn.exepath(cmd)
        if cmd == "py" and exe == "" and vim.fn.has("win32") == 1 then exe = "py.exe" end
        if exe ~= "" and (cmd == "py" or not exe:lower():find("windowsapps",1,true)) then
            local ok, proc = pcall(vim.system,{exe,"-I","-B","-c",
                "import sys, PySide6.QtWidgets; print(sys.executable)"},{text=true})
            local result = ok and proc:wait(4000)
            if result and result.code == 0 then
                python = vim.trim(result.stdout)
                return python
            end
        end
    end
end

function M.model(ctx)
    local tree = require("qt-assistant.core.widget_layout").scan(ctx)
    local view = require("qt-assistant.core.widget_instances").expand(tree)
    require("qt-assistant.core.widget_paint").prepare(view)
    simulation.bind(view,ctx)
    local ids, nodes = {}, {}
    for i,n in ipairs(view) do ids[n] = i end
    for i,n in ipairs(view) do
        local props = vim.tbl_extend("force",{},n.props)
        if n.dynamic_text and n.initial_text then props.text = n.initial_text end
        local bindings = vim.tbl_extend("force",{},n.bindings or {})
        if n.instance and not n.preview_id then bindings = {} end
        nodes[i] = {
            id=i, parent=ids[n.parent], kind=n.kind, base=n.base_kind,
            name=n.display_name or n.alias or n.name or n.kind, line=n.start_line,
            paint=n.paint, row=n.row, col=n.column, rs=n.rowspan, cs=n.colspan,
            props=props, bindings=bindings, overrides=simulation.snapshot(n),
            instance=n.instance or false, dynamic=n.dynamic_text or false,
            source=n.element == "cpp" and "cpp" or "ui",
        }
    end
    return {title=vim.fs.basename(ctx.cpp or ctx.ui),nodes=nodes}, view
end

function M.stop()
    if active then
        local job = active
        active = nil
        if vim.fn.jobwait({job},0)[1] == -1 then
            vim.fn.jobstop(job)
            vim.fn.jobwait({job},1500)
        end
    end
end

function M.status()
    if active and vim.fn.jobwait({active},0)[1] == -1 then
        return "Qt 预览运行中 · PID " .. vim.fn.jobpid(active)
    end
    return "Qt 预览已关闭"
end

local function dispatch(msg,view,ctx)
    if type(msg) ~= "table" then return end
    local n = view[msg.id]
    if not n then return end
    if msg.action == "locate" then
        local path = n.element == "cpp" and ctx.cpp or ctx.ui
        if path and vim.fn.filereadable(path) == 1 then
            vim.cmd("hide edit " .. vim.fn.fnameescape(path))
            api.nvim_win_set_cursor(0,{math.min(n.start_line,api.nvim_buf_line_count(0)),0})
            vim.cmd("normal! zz")
        end
    elseif msg.action == "reset" then
        simulation.reset(n)
    elseif msg.action == "set" and type(msg.key) == "string" and type(msg.value) == "string" then
        simulation.set(n,msg.key,msg.value,msg.variable == true)
    end
end

function M.open(file)
    local path = vim.fs.normalize(file or api.nvim_buf_get_name(0))
    local ctx = require("qt-assistant.core.connections").session(path,true)
    if not ctx then return false end
    local model,view = M.model(ctx)
    if #view == 0 then
        vim.notify("QtWidgets · 未识别到控件",vim.log.levels.WARN)
        return false
    end
    local exe = interpreter()
    if not exe then
        vim.notify("QtWidgets 需要 Python 和 PySide6，可用 :QtWidgetTree 查看源码结构",vim.log.levels.ERROR)
        return false
    end
    M.stop()
    local pending, errors = "", ""
    local job = vim.fn.jobstart({exe,"-I","-B",script},{
        cwd=vim.fs.dirname(script),
        on_stdout=function(id, data)
            if id ~= active then return end
            for i,part in ipairs(data) do
                pending = pending .. part
                if i < #data then
                    local ok,msg = pcall(vim.json.decode,pending)
                    pending = ""
                    if ok then dispatch(msg,view,ctx) end
                end
            end
        end,
        on_stderr=function(_,data) errors = (errors .. table.concat(data,"\n")):sub(-1500) end,
        on_exit=function(id,code)
            if active ~= id then return end
            active = nil
            if code ~= 0 then vim.notify("Qt 预览退出 · " .. errors,vim.log.levels.ERROR) end
        end,
    })
    if job <= 0 then
        vim.notify("无法启动 Qt 预览",vim.log.levels.ERROR)
        return false
    end
    active = job
    vim.fn.chansend(job,vim.json.encode(model) .. "\n")
    vim.fn.chanclose(job,"stdin")
    return true
end

api.nvim_create_autocmd("VimLeavePre",{callback=M.stop})
return M
