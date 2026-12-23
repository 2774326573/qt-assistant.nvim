local M = {}
local api = vim.api

local function geometry(kind, count)
    local cols, rows = vim.o.columns, vim.o.lines - vim.o.cmdheight - 2
    local width = math.min(cols - 2, 112, math.max(74, math.floor(cols * .8)))
    local height = math.min(rows, 19, math.max(16, math.floor(rows * .75)))
    local left = math.min(22, math.max(10, math.floor(width * .28)))
    local col = math.floor((cols - width - 2) / 2)
    if kind == "menu" then
        width = left
    elseif kind == "settings" then
        width, col = width - left - 2, col + left + 2
    else
        if kind == "guide" then
            width, height = math.min(112, cols - 4), math.min(42, math.floor(rows * .86))
        else
            width, height = math.min(56, cols - 4), math.min(rows, count)
        end
        col = math.floor((cols - width - 2) / 2)
    end
    return { relative="editor", width=math.max(1,width), height=math.max(1,height),
        row=math.max(0, math.floor((rows-height)/2)), col=math.max(0,col) }
end

function M.open(kind, title, footer, count)
    local buf = api.nvim_create_buf(false,true)
    vim.bo[buf].bufhidden = "wipe"
    local opts = geometry(kind,count)
    opts.style, opts.border, opts.title = "minimal", "rounded", " "..title.." "
    opts.zindex = ({guide=65, prompt=75})[kind] or 52
    if vim.fn.has("nvim-0.10")==1 then opts.footer=" "..footer.." " end
    local win = api.nvim_open_win(buf,true,opts)
    vim.wo[win].sidescrolloff=0
    local resize = api.nvim_create_autocmd("VimResized", {callback=function()
        if api.nvim_win_is_valid(win) then api.nvim_win_set_config(win,geometry(kind,count)) end
    end})
    api.nvim_create_autocmd("BufWipeout", {buffer=buf, once=true, callback=function()
        api.nvim_del_autocmd(resize)
    end})
    return win,buf
end

function M.click(win, callback)
    local mouse = vim.fn.getmousepos()
    if mouse.winid ~= win or mouse.line < 1 then return end
    api.nvim_set_current_win(win)
    api.nvim_win_set_cursor(win,{mouse.line,0})
    callback()
end

function M.prompt(label, items, value, callback)
    local win,buf = M.open("prompt",label,items and "↑↓ 选择   Enter 确认   Esc 取消" or "Enter 确认   Esc 取消",items and #items or 1)
    vim.bo[buf].filetype="qt_assistant_prompt"
    vim.wo[win].wrap=false
    vim.wo[win].cursorline=true
    api.nvim_buf_set_lines(buf,0,-1,false,items or {value})
    vim.bo[buf].modifiable=not items
    local function close()
        vim.cmd("stopinsert")
        api.nvim_win_close(win,true)
    end
    local function accept()
        local result=vim.fn.getline(".")
        close()
        callback(result)
    end
    local function map(mode,key,action)
        vim.keymap.set(mode,key,action,{buffer=buf,silent=true})
    end
    map({"n","i"},"<Esc>",close)
    map({"n","i"},"<CR>",accept)
    map("n","q",close)
    if items then
        map("n","<LeftMouse>",function() M.click(win,accept) end)
    else
        vim.cmd("startinsert!")
    end
end

return M
