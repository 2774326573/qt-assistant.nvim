local M={}
local ref=require("qt-assistant.core.reference")
local panel=require("qt-assistant.ui.panel")
local api,fn=vim.api,vim.fn
local categories={
    {"常用函数与示例","common"},{"Xmake 中文速查","xmake"},{"Qt CMake 中文速查","qt"},
    {"CMake 命令、函数与宏","command"},{"CMake 变量","variable"},
    {"CMake 属性","property"},{"CMake 模块","module"},
    {"CMake 策略","policy"},{"CMake 生成器表达式","genex"},
}
local function sample(item,lines)
    if item.example then return item.example end
    local block={}
    for _,line in ipairs(lines) do
        if #block>0 and line:match("^%s*:") then break end
        if line:match("^%s+%w[%w_]*%(") or (#block>0 and line:match("^%s+")) then
            table.insert(block,vim.trim(line))
        elseif #block>0 then break end
    end
    if #block>0 then return table.concat(block,"\n") end
    return item.name
end

function M.show(item,brief)
    local original=ref.lines(item)
    local lines=original
    if brief and not item.description then
        local summary={}
        for _,line in ipairs(lines) do
            local text=vim.trim(line)
            if text~="" and text~=item.name and not text:match("^[-=^]+$")
                and not text:match("^%.%. ") and not text:match("^:%w+: ") then
                table.insert(summary,text)
                if #summary==8 then break end
            end
        end
        if #summary>0 then lines=summary end
    end
    local win,buf=panel.open(brief and "prompt" or "guide",item.name,
        brief and "Enter 详情   y 复制   q 关闭" or "y 复制   r 相关   / 搜索   q 返回",12)
    local body={"  "..item.group.."   ·   "..(item.description and "插件内置" or "本机 cmake --help"),""}
    for i,line in ipairs(lines) do
        if brief and i>8 then break end
        table.insert(body,"  "..line)
    end
    if item.related then vim.list_extend(body,{"","  相关  "..item.related}) end
    api.nvim_buf_set_lines(buf,0,-1,false,body)
    vim.bo[buf].modifiable=false
    vim.wo[win].wrap=true
    vim.wo[win].spell=false
    api.nvim_buf_add_highlight(buf,-1,"Title",0,0,-1)
    local function close() api.nvim_win_close(win,true) end
    local function map(key,cb) vim.keymap.set("n",key,cb,{buffer=buf,silent=true}) end
    map("q",close)
    map("<Esc>",close)
    map("y",function()
        fn.setreg('"',sample(item,original))
        vim.notify("已复制示例、语法或条目名，可用 p 粘贴")
    end)
    if brief then map("<CR>",function() close(); M.show(item) end) end
    map("r",function()
        local names={}
        for word in (item.related or table.concat(lines,"\n"):gsub(":command:\x60([%w_]+)\x60","|%1|")):gmatch(
            item.related and "%S+" or "|([%w_]+)|") do
            if not vim.tbl_contains(names,word) then table.insert(names,word) end
        end
        if #names==0 then return vim.notify("没有关联条目") end
        vim.ui.select(names,{prompt="关联条目"},function(name)
            if not name then return end
            local next_item=ref.find(name,item.group:match("^Xmake") and "xmake" or "cmake")
            if next_item and api.nvim_win_is_valid(win) then close();M.show(next_item) end
        end)
    end)
end

function M.search(query,filter)
    local items
    if filter=="common" then
        items=vim.tbl_filter(function(i) return i.example and not i.generated end,ref.list())
    else items=ref.list(filter) end
    if query and query~="" then
        local matched=fn.matchfuzzy(items,query,{key="name"})
        items=matched
    end
    if #items==0 then return vim.notify("没有匹配条目，请确认查询词及 cmake 是否在 PATH 中") end
    vim.ui.select(items,{prompt="构建参考 · "..#items.." 项",format_item=function(i)
        return i.name.."    "..i.group
    end},function(i) if i then M.show(i) end end)
end

function M.open(query)
    if query and query~="" then
        local filter,term=query:match("^(%w+)%s+(.+)$")
        if not vim.tbl_contains({"cmake","xmake","qt"},filter) then filter,term=nil,query end
        if vim.tbl_contains({"cmake","xmake","qt"},term) then return M.search("",term) end
        local item=ref.find(term,filter=="qt" and "cmake" or filter)
        if item then return M.show(item) end
        return M.search(term,filter)
    end
    local choices={"搜索全部条目"}
    for _,v in ipairs(categories) do table.insert(choices,v[1]) end
    vim.ui.select(choices,{prompt="构建参考手册"},function(_,i)
        if i==1 then
            vim.ui.input({prompt="函数、变量或宏名  "},function(q) if q then M.search(q) end end)
        elseif i then M.search("",categories[i-1][2]) end
    end)
end

function M.word()
    local line=api.nvim_get_current_line()
    local col=api.nvim_win_get_cursor(0)[2]
    local left=line:sub(1,col):match("[%w_]*$") or ""
    local name=left..(line:sub(col+1):match("^[%w_]*") or "")
    local prefix=line:sub(1,col-#left):match("([%w_]+[%.:])$")
    if prefix and not (vim.bo.filetype=="cmake" or api.nvim_buf_get_name(0):match("%.cmake$")) then
        if prefix:sub(-1)==":" then prefix="target:" end
        return prefix..name
    end
    return name
end

function M.attach(buf)
    if vim.bo[buf].buftype~="" then return end
    local path=api.nvim_buf_get_name(buf):gsub("\\","/")
    local system
    if path:match("/CMakeLists%.txt$") or path:match("%.cmake$") then system="cmake"
    elseif path:match("/xmake%.lua$") or (path:match("/mk/.*%.lua$") and fn.findfile("xmake.lua",fn.fnamemodify(path,":h")..";")~="") then
        system="xmake"
    else return end
    local previous=api.nvim_buf_call(buf,function()return fn.maparg("K","n",false,true)end)
    if previous.desc=="Qt 构建参考 / 原有帮助" then return end
    if previous.buffer==1 and previous.callback~=vim.lsp.buf.hover and previous.desc~="Hover" then return end
    local function lookup()
        local item=ref.find(M.word(),system)
        if item then M.show(item,true);return end
        if previous.callback then return previous.callback() end
        if previous.rhs and previous.rhs~="" then
            return api.nvim_feedkeys(api.nvim_replace_termcodes(previous.rhs,true,false,true),"n",false)
        end
        vim.cmd("normal! K")
    end
    vim.keymap.set("n","K",lookup,{buffer=buf,desc="Qt 构建参考 / 原有帮助"})

end
return M
