-- Keep one bounded terminal scrollback. Hiding the split never kills a GUI app.
local M = {}
local api, uv = vim.api, vim.uv
local last
local leaving = false
local start

-- GUI executables on Windows need redirected pipes instead of a pseudoconsole.
function M.is_gui(exe)
    if not exe or vim.fn.has("win32") == 0 then return false end
    local fd = uv.fs_open(exe,"r",0)
    if not fd then return false end
    local offset = uv.fs_read(fd,4,60)
    local gui = false
    if offset and #offset == 4 then
        local a,b,c,d = offset:byte(1,4)
        local pe = uv.fs_read(fd,94,a + b*256 + c*65536 + d*16777216)
        -- PE signature + COFF header + 68 bytes into either optional header.
        gui = pe and pe:sub(1,4) == "PE\0\0" and pe:sub(93,94) == "\2\0"
    end
    uv.fs_close(fd)
    return gui
end

local function hide(run)
    if api.nvim_win_is_valid(run.win) and api.nvim_win_get_buf(run.win) == run.buf then
        if not pcall(api.nvim_win_close,run.win,false) then
            api.nvim_win_set_buf(run.win,api.nvim_create_buf(true,false))
        end
    end
end

local function show(run, enter)
    local win = vim.fn.bufwinid(run.buf)
    if win == -1 then
        win = api.nvim_open_win(run.buf,enter,{
            split="below", win=-1, style="minimal",
            height=math.max(1,math.min(14,math.floor(vim.o.lines/3))),
        })
    elseif enter then
        api.nvim_set_current_win(win)
    end
    run.win = win
end

function M.show()
    if not last or not api.nvim_buf_is_valid(last.buf) then
        return vim.notify("暂无 Qt 运行输出",vim.log.levels.INFO)
    end
    show(last,true)
end

local function snapshot(run)
    if not run then return { phase = "idle" } end
    return {
        phase = run.running and (run.stopping and "stopping" or "running") or (run.phase or "exited"),
        job = run.job,
        pid = run.pid,
        argv = vim.deepcopy(run.spec.argv),
        cwd = run.spec.cwd,
        kind = run.spec.kind,
        owner = run.spec.owner,
        code = run.code,
    }
end

local function allowed(request)
    return not request.can_start or request.can_start()
end

local function request_stop(run)
    if run.stopping then return true end
    run.stopping = true
    if run.handle then
        if run.handle:is_closing() or run.handle:kill("sigterm") ~= nil then return true end
        run.stopping = false
        return false
    end
    local ok, stopped = pcall(vim.fn.jobstop, run.job)
    if not ok or stopped ~= 1 then
        run.stopping = false
        return false
    end
    return true
end

local function send(run, text)
    if run.channel and api.nvim_buf_is_valid(run.buf) then
        -- A terminal can be closed before a queued stdout/exit callback runs.
        pcall(api.nvim_chan_send, run.channel, text)
    end
end

local function complete(run, code)
    if not run.running then return end
    local stopped = run.stopping
    run.running, run.stopping, run.code = false, false, code
    run.phase = stopped and "stopped" or "exited"
    if leaving then return end
    send(run, ("\r\n[Qt 退出码 %d]\r\n"):format(code))
    if code == 0 or stopped then
        hide(run)
    else
        vim.notify("Qt 程序退出码 " .. code .. "，可用 :QtOutput 查看输出", vim.log.levels.ERROR)
    end

    local pending, waiters = run.pending, run.waiters
    run.pending, run.waiters = nil, {}
    if last == run and pending and allowed(pending) then
        start(pending)
    end
    for _, waiter in ipairs(waiters) do waiter(snapshot(run)) end
end

-- Neovim jobstart sets SW_HIDE on Windows. Keep Qt's first ShowWindow
-- visible while redirecting stdout and stderr into the existing log buffer.
local function spawn_gui(run, options)
    local spec = run.spec
    local env = vim.fn.environ()
    if options.env.PATH then env.Path = nil end
    local vars = {}
    for key, value in pairs(vim.tbl_extend("force", env, options.env)) do
        table.insert(vars, key .. "=" .. value)
    end
    local pipes = { uv.new_pipe(false), uv.new_pipe(false) }
    local pending, exit_code, timer = 2, nil, nil
    local function close_pipes()
        for _, pipe in ipairs(pipes) do
            if not pipe:is_closing() then pipe:close() end
        end
    end
    local function finish()
        if timer then timer:stop(); timer:close() end
        close_pipes()
        options.on_exit(nil, exit_code)
    end
    local ok, handle, pid = pcall(uv.spawn, spec.argv[1], {
        args = vim.list_slice(spec.argv, 2),
        cwd = spec.cwd, env = vars, hide = false,
        stdio = { nil, pipes[1], pipes[2] },
    }, function(code, signal)
        run.handle:close()
        exit_code = signal == 0 and code or 128 + signal
        if pending == 0 then return finish() end
        -- A child may inherit a pipe. Bound the wait for the final log lines.
        timer = uv.new_timer()
        timer:start(250, 0, finish)
    end)
    if not ok or not handle then
        close_pipes()
        return false, ok and pid or handle
    end
    run.handle, run.pid = handle, pid
    for stream, pipe in ipairs(pipes) do
        pipe:read_start(function(err, data)
            if not data or err then
                if pipe:is_closing() then return end
                pipe:close()
                pending = pending - 1
                if pending == 0 and exit_code then finish() end
                return
            end
            vim.schedule(function()
                if not leaving then
                    run.watch_meta(stream, data)
                    send(run, (data:gsub("\r?\n", "\r\n")))
                end
            end)
        end)
    end
    return true, pid
end

api.nvim_create_autocmd("VimLeavePre", {
    group = api.nvim_create_augroup("QtAssistantRunCleanup", { clear = true }),
    callback = function()
        leaving = true
        local run = last
        if not run or not run.running then return end
        run.pending = nil
        request_stop(run)
        vim.wait(1500, function() return not run.running end, 25)
    end,
})

start = function(request)
    if leaving or not allowed(request) then return false end
    if last and api.nvim_buf_is_valid(last.buf) then
        hide(last)
        if api.nvim_buf_is_valid(last.buf) then
            vim.bo[last.buf].bufhidden = "wipe"
            if vim.fn.bufwinid(last.buf) == -1 then api.nvim_buf_delete(last.buf, { force = true }) end
        end
    end

    local spec = request.spec
    local run = { buf = api.nvim_create_buf(false, true), spec = spec, running = true, waiters = {} }
    local meta = require("qt-assistant.core.metatypes")
    run.watch_meta = meta.runtime_watcher(function(t)
        vim.schedule(function()
            if not leaving and last == run then vim.notify(meta.runtime_message(t), vim.log.levels.WARN) end
        end)
    end)
    last = run
    show(run, not spec.gui)
    local options = { cwd = spec.cwd, env = { QT_FORCE_STDERR_LOGGING = "1", QT_LOGGING_TO_CONSOLE = "1" } }
    if spec.paths and spec.paths ~= "" then
        options.env.PATH = spec.paths .. (vim.fn.has("win32") == 1 and ";" or ":") .. vim.env.PATH
    end
    if spec.gui or #api.nvim_list_uis() == 0 then
        run.channel = api.nvim_open_term(run.buf, {})
        local function append(_, data, stream)
            if not data then return end
            local chunk = table.concat(data, "\n")
            if chunk == "" then return end
            run.watch_meta(stream or "stdout", chunk)
            send(run, (chunk:gsub("\r?\n", "\r\n")))
        end
        options.on_stdout, options.on_stderr = append, append
    else
        options.term = true
        options.on_stdout = function(_, data)
            if data then run.watch_meta("stdout", table.concat(data, "\n")) end
        end
    end
    options.on_exit = function(_, code) vim.schedule(function() complete(run, code) end) end
    local ok, id
    if spec.gui and vim.fn.has("win32") == 1 then
        ok, id = spawn_gui(run, options)
    else
        ok, id = pcall(vim.fn.jobstart, spec.argv, options)
        if ok and id > 0 then
            run.job = id
            local valid, pid = pcall(vim.fn.jobpid, id)
            if valid then run.pid = pid end
        end
    end
    if not ok or id <= 0 then
        run.running, run.phase = false, "failed"
        hide(run)
        vim.notify("无法启动 " .. spec.argv[1] .. " (" .. tostring(id) .. ")", vim.log.levels.ERROR)
        return false
    end
    vim.bo[run.buf].bufhidden = "hide"
    vim.bo[run.buf].scrollback = 10000
    vim.keymap.set({ "n", "t" }, "<Esc>", function() hide(run) end, { buffer = run.buf })
    return true
end

local function launch(argv, cwd, gui, paths, opts)
    return {
        spec = { argv = vim.deepcopy(argv), cwd = cwd, gui = gui, paths = paths, kind = opts.kind, owner = opts.owner },
        can_start = opts.can_start,
    }
end

function M.start(argv, cwd, gui, paths, opts)
    if last and last.running then
        M.show()
        vim.notify("已有 Qt 程序在运行，请先停止该程序", vim.log.levels.WARN)
        return false
    end
    return start(launch(argv, cwd, gui, paths, opts or {}))
end

-- Replace a live task only once actual job exit has been observed. Later
-- requests coalesce into one replacement, rather than overlapping two jobs.
local function replace(request, match)
    if leaving or not allowed(request) then return false end
    if not last or not last.running then return start(request) end
    if match and not match(snapshot(last)) then
        vim.notify("另一个 Qt 任务正在运行，未自动替换", vim.log.levels.WARN)
        return false
    end
    if #last.waiters > 0 then return false end
    last.pending = request
    if request_stop(last) then return true end
    last.pending = nil
    vim.notify("未能停止当前 Qt 任务", vim.log.levels.WARN)
    return false
end

function M.replace(argv, cwd, gui, paths, opts)
    opts = opts or {}
    return replace(launch(argv, cwd, gui, paths, opts), opts.match)
end

function M.stop(opts)
    opts = opts or {}
    local run = last
    if not run or not run.running or (opts.match and not opts.match(snapshot(run))) then
        if not opts.quiet then vim.notify("当前没有运行中的 Qt 程序") end
        return false
    end
    run.pending = nil
    if opts.on_exit then table.insert(run.waiters, opts.on_exit) end
    if request_stop(run) then return true end
    if opts.on_exit then table.remove(run.waiters) end
    if not opts.quiet then vim.notify("未能停止当前 Qt 任务", vim.log.levels.WARN) end
    return false
end

function M.restart()
    if not last then
        vim.notify("没有可重启的 Qt 程序")
        return false
    end
    return replace({ spec = last.spec })
end

function M.status()
    return snapshot(last)
end

function M.show_status()
    local info = M.status()
    local states = {
        idle = "尚未运行", running = "运行中", stopping = "正在停止",
        stopped = "已停止", exited = "已退出", failed = "启动失败",
    }
    local msg = "Qt 运行状态：" .. states[info.phase]
    if info.pid then msg = msg .. " · PID " .. info.pid end
    if info.argv then msg = msg .. " · " .. info.argv[1] end
    if info.code ~= nil then msg = msg .. " · 退出码 " .. info.code end
    vim.notify(msg)
end

return M
