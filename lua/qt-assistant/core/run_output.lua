-- Keep one bounded terminal scrollback. Hiding the split never kills a GUI app.
local M = {}
local api, uv = vim.api, vim.uv
local last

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

function M.start(argv, cwd, gui, paths)
    if last and last.running then
        M.show()
        return vim.notify("已有 Qt 程序在运行，请先关闭该程序",vim.log.levels.WARN)
    end
    if last and api.nvim_buf_is_valid(last.buf) then
        hide(last)
        vim.bo[last.buf].bufhidden = "wipe"
        if vim.fn.bufwinid(last.buf) == -1 then api.nvim_buf_delete(last.buf,{force=true}) end
    end
    local run = {buf=api.nvim_create_buf(false,true),running=true}
    last = run
    show(run,not gui)
    local opts = {cwd=cwd,env={QT_FORCE_STDERR_LOGGING="1",QT_LOGGING_TO_CONSOLE="1"}}
    local channel
    -- A headless Windows pseudoconsole writes to the host instead of the buffer.
    if gui or #api.nvim_list_uis() == 0 then
        if paths and paths ~= "" then opts.env.PATH = paths .. ";" .. vim.env.PATH end
        channel = api.nvim_open_term(run.buf,{})
        local function append(_,data)
            if data and api.nvim_buf_is_valid(run.buf) then
                local text = table.concat(data,"\n"):gsub("\r?\n","\r\n")
                api.nvim_chan_send(channel,text)
            end
        end
        opts.on_stdout, opts.on_stderr = append, append
    else
        opts.term = true
    end
    local function finish(code)
        run.running = false
        if channel and api.nvim_buf_is_valid(run.buf) then
            api.nvim_chan_send(channel,("\r\n[Qt 退出码 %d]\r\n"):format(code))
        end
        if code == 0 then
            hide(run)
        else
            vim.notify("Qt 程序退出码 " .. code .. "，可用 :QtOutput 查看输出",vim.log.levels.ERROR)
        end
    end
    opts.on_exit = function(_,code) vim.schedule(function() finish(code) end) end
    local ok, id = pcall(vim.fn.jobstart,argv,opts)
    if not ok or id <= 0 then
        run.running = false
        hide(run)
        return vim.notify("无法启动 " .. argv[1] .. " (" .. tostring(id) .. ")",vim.log.levels.ERROR)
    end
    vim.bo[run.buf].bufhidden = "hide"
    vim.bo[run.buf].scrollback = 10000
    vim.keymap.set({"n","t"},"<Esc>",function() hide(run) end,{buffer=run.buf})
end

return M
