local M = {}
local api, fn = vim.api, vim.fn
local profiles = require("qt-assistant.core.profiles")
local panel = require("qt-assistant.ui.panel")
local pages = {
    {"快速开始","start"}, {"项目设置","custom"}, {"Qt 工具链","versions"},
    {"构建配置","xmake"}, {"多版本管理","versions"}, {"调试配置","debug"},
    {"脚本管理","ps1"}, {"环境变量","custom"}, {"第三方依赖","cmake"},
    {"模板管理","custom"}, {"使用文档","start"}, {"故障诊断","faq"},
}
local page_icons = { "", "", "", "", "", "", "", "", "", "", "", "" }
local action_icons = {
    ["新增"]="", ["复制"]="", ["删除"]="", ["编辑"]="", ["保存"]="",
    ["预览"]="", ["查看"]="", ["阅读"]="", ["检查"]="", ["选择"]="",
    ["恢复"]="", ["设为"]="", ["调试"]="", ["打开"]="",
}
local function warn(err) vim.notify(tostring(err), vim.log.levels.WARN) end
local function guard(f)
    return function(...)
        local ok,err = pcall(f,...)
        if not ok then warn(err) end
    end
end
local function choice(prompt,items,cb)
    panel.prompt(prompt,items,nil,guard(function(x) if x then cb(x) end end))
end
local function input(label,value,cb)
    panel.prompt(label,nil,value,guard(function(x)
        if x then cb(vim.trim(x)) end
    end))
end
local function fill(buf,lines)
    vim.bo[buf].modifiable = true
    api.nvim_buf_set_lines(buf,0,-1,false,lines)
    vim.bo[buf].modifiable = false
end

local active
function M.open(index, wizard)
    local root = profiles.root()
    if active and api.nvim_win_is_valid(active.win) and not api.nvim_win_is_valid(active.nav) then
        active.close()
        if active then return end
    end
    if active and api.nvim_win_is_valid(active.win) then
        if vim.bo.filetype ~= "qt_assistant_settings" and root ~= active.root then return warn("请先关闭另一项目的设置页") end
        api.nvim_set_current_win(active.win)
        active.show(index or 1)
        if wizard then active.new() end
        return
    end
    local ok, data = pcall(profiles.load,root)
    if not ok then return warn(data) end
    local saved = vim.deepcopy(data)
    local p = data.items[1] or profiles.new(root,"default")
    for _,item in ipairs(data.items) do if item.name == data.default then p=item end end
    if #data.items == 0 then data.items[1]=p end
    local initial = vim.deepcopy(data)

    local origin = api.nvim_get_current_win()
    local nav,menu = panel.open("menu","Qt Assistant","Tab 切换")
    local win,buf = panel.open("settings","项目配置","Enter 编辑   Ctrl-S 保存   ? 帮助   Esc 关闭")
    for _,b in ipairs({buf,menu}) do
        vim.bo[b].buftype,vim.bo[b].bufhidden,vim.bo[b].swapfile = "nofile","wipe",false
        vim.bo[b].filetype="qt_assistant_settings"
    end
    for _,w in ipairs({win,nav}) do
        local o=vim.wo[w]
        o.number,o.relativenumber,o.cursorline,o.wrap,o.signcolumn=false,false,true,w==win,"no"
    end
    local page,actions,show,new = index or 1,{}
    local hints,tip,pending = {},nil,nil
    local function hide_tip()
        if pending then
            if not pending:is_closing() then pending:stop();pending:close() end
            pending=nil
        end
        if tip and api.nvim_win_is_valid(tip) then api.nvim_win_close(tip,true) end
        tip=nil
    end
    local function hover()
        hide_tip()
        if api.nvim_get_current_win()~=win then return end
        local row=api.nvim_win_get_cursor(win)[1]
        local hint=hints[row]
        if not hint then return end
        local timer
        timer=vim.defer_fn(function()
            if timer~=pending then return end
            pending=nil
            if api.nvim_get_current_win()~=win or api.nvim_win_get_cursor(win)[1]~=row then return end
            local width=math.max(1,math.min(88,api.nvim_win_get_width(win)-4,fn.strdisplaywidth(hint)))
            local lines,chunk={},""
            for _,ch in ipairs(fn.split(hint,"\\zs")) do
                if fn.strdisplaywidth(chunk..ch)>width then
                    table.insert(lines,chunk)
                    chunk=""
                end
                chunk=chunk..ch
            end
            table.insert(lines,chunk)
            local b=api.nvim_create_buf(false,true)
            vim.bo[b].bufhidden="wipe"
            fill(b,lines)
            local above=fn.screenrow()>vim.o.lines/2
            tip=api.nvim_open_win(b,false,{
                relative="win",win=win,anchor=above and "SW" or "NW",
                row=fn.winline()-(above and 1 or 0),col=1,
                width=width,height=math.min(#lines,math.max(1,math.floor(vim.o.lines/2)-4)),
                style="minimal",border="rounded",focusable=false,zindex=60,
            })
        end,300)
        pending=timer
    end
    api.nvim_create_autocmd({"CursorMoved","WinScrolled"},{buffer=buf,callback=hover})
    api.nvim_create_autocmd({"WinLeave","BufWipeout"},{buffer=buf,callback=hide_tip})
    local function dirty() return not vim.deep_equal(initial,data) end
    local function close()
        if dirty() and fn.confirm("丢弃未保存的更改？","&Discard\n&Cancel",2)~=1 then return end
        if api.nvim_win_is_valid(nav) then api.nvim_win_close(nav,true) end
        if api.nvim_win_is_valid(win) then api.nvim_win_close(win,true) end
        if api.nvim_win_is_valid(origin) then api.nvim_set_current_win(origin) end
    end
    api.nvim_create_autocmd("BufWipeout",{buffer=buf,once=true,callback=function()
        if active and active.win==win then active=nil end
        vim.schedule(function() if api.nvim_win_is_valid(nav) then api.nvim_win_close(nav,true) end end)
    end})
    local function save()
        for _,item in ipairs(data.items) do profiles.validate(item) end
        if not vim.deep_equal(saved,profiles.load(root)) then return warn("方案已在其他窗口更新，请重新打开") end
        local diff={}
        local function summary(d)
            local map={}
            for _,v in ipairs(d.items) do map[v.name]=v end
            return map
        end
        local old=summary(saved)
        for _,item in ipairs(data.items) do
            local prev=old[item.name]
            if not prev then table.insert(diff,"新增 " .. item.name)
            else
                for k,v in pairs(item) do
                    if v~=prev[k] then
                        local detail=(k=="env" or k=="args") and "已修改" or prev[k] .. " → " .. v
                        table.insert(diff,item.name.." / "..k.."  "..detail)
                    end
                end
            end
            old[item.name]=nil
        end
        for k in pairs(old) do table.insert(diff,"删除 "..k) end
        if saved.default~=data.default then table.insert(diff,"默认方案  "..(data.default or "插件原有流程")) end
        if #diff==0 then return vim.notify("没有变化") end
        if fn.confirm(table.concat(diff,"\n"),"&Save\n&Cancel",2)~=1 then return end
        profiles.save(root,data)
        saved,initial=vim.deepcopy(data),vim.deepcopy(data)
        show(page)
        vim.notify("已保存 "..profiles.path(root))
    end
    local function unique(name)
        assert(name~="","请填写名称")
        for _,x in ipairs(data.items) do assert(x.name~=name,"名称已存在") end
    end
    local function add(item)
        p=item
        table.insert(data.items,item)
        show(item.system=="script" and 7 or 4)
    end
    new=function()
        input("1/3  新方案名称","",function(name)
            unique(name)
            local item=profiles.new(root,name)
            choice("2/3  选择构建入口",profiles.systems,function(system)
                item.system=system
                choice("3/3  选择模式",system=="qmake" and {"Debug","Release"} or profiles.modes,function(mode)
                    item.mode=mode
                    add(item)
                end)
            end)
        end)
    end
    local function guide(key)
        if not key and page==4 then
            key=({xmake="xmake",cmake="cmake",script="ps1",qmake="start"})[p.system]
        end
        require("qt-assistant.ui.guide").open(key or pages[page][2])
    end
    show=function(n,keep)
        if not api.nvim_win_is_valid(win) then return end
        hide_tip()
        hints={[2]=root}
        page=n
        local titles={}
        local icons = vim.g.qt_assistant_icons ~= false and vim.g.have_nerd_font ~= false
        local marks = {}
        for i,item in ipairs(pages) do
            local icon = icons and page_icons[i] or string.format("%02d",i)
            local padding = string.rep(" ", math.max(1, 4-fn.strdisplaywidth(icon)))
            titles[i]=(i==page and "› " or "  ")..icon..padding..item[1]
        end
        fill(menu,titles)
        api.nvim_win_set_cursor(nav,{page,0})
        local width=api.nvim_win_get_width(win)
        local function compact(text,limit)
            if fn.strdisplaywidth(text)<=limit then return text end
            local left=fn.strcharpart(text,0,math.max(0,limit-1))
            while #left>0 and fn.strdisplaywidth(left)>=limit do
                left=fn.strcharpart(left,0,fn.strchars(left)-1)
            end
            return left.."…"
        end
        local function section(title)
            local prefix="  "..title.."  "
            return prefix..string.rep("─",math.max(0,width-fn.strdisplaywidth(prefix)-3))
        end
        local project=fn.fnamemodify(root,":t")
        local status=dirty() and "  ● 未保存" or (p.name==data.default and "  ✓ 默认" or "")
        local lines={"  Qt Assistant   /   "..pages[page][1],
            "  "..compact(project,width-5),
            "  "..p.name.."   ·   "..p.system.."   ·   "..p.mode..status,
            "",section("页面选项")}
        local values,sections={}, {[5]=true}
        actions={}
        local function note(s) table.insert(lines,"  "..s) end
        local function act(label,cb)
            local icon = icons and action_icons[fn.strcharpart(label,0,2)] or "›"
            note(icon..string.rep(" ",math.max(1,3-fn.strdisplaywidth(icon)))..label)
            marks[#lines]=icon
            actions[#lines]=guard(cb)
        end
        local function field(k,label,options)
            local pad=string.rep(" ", math.max(2,math.min(26,math.floor(width*.43))-fn.strdisplaywidth(label)))
            local value=compact(p[k]=="" and "未设置" or p[k],math.max(8,width-fn.strdisplaywidth(label..pad)-8))
            act(label..pad..value,function()
                local function update(v)
                    if k=="name" and v~=p.name then
                        unique(v)
                        if p.name==data.default then data.default=v end
                    end
                    p[k]=v
                    show(page,true)
                end
                if options then choice(label,options,update) else input(label,p[k],update) end
            end)
            if value~=p[k] and p[k]~="" then hints[#lines]=p[k] end
            values[#lines]={start=#lines[#lines]-#value,hl=p[k]=="" and "Comment" or "String"}
        end
        local function command(label,cmd)
            if fn.exists(":"..cmd)==2 then act(label,function() vim.cmd(cmd) end) end
        end
        if page==1 then
            note("先选择已有方案或新增方案，再预览命令。Ctrl-S 保存到本机。")
            note("只有设为默认并保存后，:QtBuild 才使用该方案。")
            act("新增方案向导",new)
            act("选择或管理方案",function() show(5) end)
            act("检查开发环境",function() show(12) end)
            act("阅读首次配置步骤",function() guide("start") end)
        elseif page==2 then
            field("name","方案名称")
            field("system","构建入口",profiles.systems)
            field("mode","模式",profiles.modes)
            note("")
            note("方案按项目保存。切换构建入口后，请核对参数。")
            act("方案文件    "..compact(fn.fnamemodify(profiles.path(root),":~:h").."/…json",width-23),function()
                vim.notify("项目目录\n"..root.."\n\n本机方案文件\n"..profiles.path(root))
            end)
            hints[#lines]=profiles.path(root)
            act("恢复当前方案的初始设置",function()
                local reset=profiles.new(root,p.name)
                for k,v in pairs(reset) do p[k]=v end
                show(page)
            end)
        elseif page==3 then
            field("qt","Qt 根目录")
            note("设置子进程 QTDIR 和 PATH。留空继承当前环境。")
            note("当前 QTDIR  "..(vim.env.QTDIR or "未设置"))
            note("当前 qmake  "..fn.exepath("qmake"))
            field("generator","CMake 生成器")
            field("make","qmake 的 make 工具")
        elseif page==4 then
            field("system","构建入口",profiles.systems)
            field("mode","模式",profiles.modes)
            if p.system=="script" then
                act("编辑脚本及参数",function() show(7) end)
            else
                field("target",p.system=="qmake" and ".pro 文件" or "目标（留空构建默认目标）")
                field("directory","构建目录")
                field("args","配置参数 JSON")
                note("配置参数示例  "..({cmake='["-DBUILD_TESTING=ON"]',xmake='["-a","x64"]',qmake='["CONFIG+=console"]'})[p.system])
                note("直接构建会先配置。团队有构建脚本时，请选择 script。")
            end
        elseif page==5 then
            for _,item in ipairs(data.items) do
                act((p==item and "● " or "○ ")..item.name..(data.default==item.name and "   默认" or ""),
                    function() p=item; show(5,true) end)
            end
            act("新增",new)
            act("复制当前方案",function()
                input("新名称",p.name.."-copy",function(name)
                    unique(name)
                    local copy=vim.deepcopy(p)
                    copy.name=name
                    add(copy)
                end)
            end)
            act("编辑当前方案",function() show(2) end)
            act("设为默认",function() data.default=p.name; show(5) end)
            act("恢复插件原有构建流程",function() data.default=nil; show(5) end)
            act("删除当前方案",function()
                assert(#data.items>1,"请保留一个方案，或恢复插件原有构建流程")
                if fn.confirm("删除 "..p.name.."？","&Delete\n&Cancel",2)~=1 then return end
                if data.default==p.name then data.default=nil end
                for i,item in ipairs(data.items) do if p==item then table.remove(data.items,i);break end end
                p=data.items[1];show(5)
            end)
        elseif page==6 then
            field("program","程序路径")
            field("cwd","工作目录（留空使用程序目录）")
            field("adapter","已注册的 nvim-dap 适配器")
            act("调试已有程序",function()
                local dap=require("dap")
                local program=profiles.absolute(root,p.program)
                assert(fn.filereadable(program)==1,"找不到调试程序")
                assert(dap.adapters[p.adapter],"请先注册 DAP 适配器")
                local _,env=profiles.plan(root,p)
                dap.run({name=p.name,type=p.adapter,request="launch",program=program,env=env,
                    cwd=p.cwd=="" and fn.fnamemodify(program,":h") or profiles.absolute(root,p.cwd)})
            end)
            command("查看插件调试状态","QtDebugStatus")
            command("配置调试环境","QtDebugSetup")
        elseif page==7 then
            note("只执行已审阅的脚本。路径可相对于项目根目录。")
            act("使用脚本构建",function() p.system="script";show(7) end)
            field("script","脚本路径")
            field("target","脚本目标占位符")
            field("args","参数 JSON")
            note('示例  ["-Mode","{mode}"]   支持 {root} {name} {target} {mode}')
            note("PS1、Shell 或可执行程序。BAT/CMD 仅支持无参数。")
            command("打开项目脚本管理器","QtScripts")
        elseif page==8 then
            note("只影响本方案的子进程。明文保存，请勿填入密码或令牌。")
            note('示例  {"MY_SDK":"D:/SDK"}')
            act("编辑环境变量 JSON（值已隐藏）",function()
                input("环境变量",p.env,function(v) p.env=v;show(8) end)
            end)
        elseif page==9 then
            field("toolchain","CMake 工具链文件")
            note("可填写 vcpkg/scripts/buildsystems/vcpkg.cmake 的实际路径。")
            command("查看第三方库","QtThirdPartyList")
            command("添加第三方库","QtAddThirdParty")
            command("添加 Qt 模块","QtAddModule")
        elseif page==10 then
            command("打开自定义模板目录","QtTemplatesOpenCustomDir")
            command("重新加载模板","QtTemplatesReload")
            command("新建 Qt 项目","QtNewProject")
            command("生成 CMake 预设","QtCMakePresets")
            for _,key in ipairs({"xmake","cmake","ps1"}) do
                act("查看并复制 "..key.." 示例",function() guide(key) end)
            end
        elseif page==11 then
            act("构建参考手册 · 函数、宏与变量",function()
                require("qt-assistant.ui.reference").open()
            end)
            local g=require("qt-assistant.ui.guide")
            for _,key in ipairs(g.topics) do act(g.titles[key],function() guide(key) end) end
        else
            for _,tool in ipairs({"cmake","xmake","qmake","ninja","clangd","powershell","pwsh"}) do
                local path=fn.exepath(tool)
                note(tool.."   "..(path~="" and compact(path,width-8-#tool) or "未找到"))
                if path~="" then hints[#lines]=path end
            end
            command("运行 QtDoctor","QtDoctor")
            act("常见故障排查",function() guide("faq") end)
        end
        note("")
        table.insert(lines,section("常用操作"))
        sections[#lines]=true
        act("查看本页指南  ?",function()
            guide()
        end)
        act("保存全部方案  Ctrl-S",guard(save))
        act("预览并构建当前方案",function()
            local steps=profiles.plan(root,p)
            local preview={}
            for _,s in ipairs(steps) do table.insert(preview,s.cwd.."\n"..vim.json.encode(s.argv)) end
            if fn.confirm(table.concat(preview,"\n\n"),"&Build\n&Cancel",2)==1 then profiles.build(root,p) end
        end)
        local row=keep and api.nvim_win_get_cursor(win)[1] or 1
        fill(buf,lines)
        if not actions[row] then for i=1,#lines do if actions[i] then row=i;break end end end
        api.nvim_win_set_cursor(win,{row,0})
        local ns=api.nvim_create_namespace("qt-assistant-settings")
        api.nvim_buf_clear_namespace(buf,ns,0,-1)
        api.nvim_buf_clear_namespace(menu,ns,0,-1)
        api.nvim_buf_add_highlight(buf,ns,"Title",0,0,-1)
        api.nvim_buf_add_highlight(buf,ns,"Directory",1,0,-1)
        api.nvim_buf_add_highlight(buf,ns,"Type",2,0,-1)
        if status~="" then
            api.nvim_buf_add_highlight(buf,ns,dirty() and "DiagnosticWarn" or "String",2,#lines[3]-#status,-1)
        end
        for i=4,#lines do
            if sections[i] then
                local split=(lines[i]:find("─",1,true) or (#lines[i]+1))-1
                api.nvim_buf_add_highlight(buf,ns,"Title",i-1,0,split)
                api.nvim_buf_add_highlight(buf,ns,"FloatBorder",i-1,split,-1)
            elseif values[i] then
                api.nvim_buf_add_highlight(buf,ns,values[i].hl,i-1,values[i].start,-1)
            elseif not actions[i] then
                api.nvim_buf_add_highlight(buf,ns,"Comment",i-1,0,-1)
            end
        end
        for row,icon in pairs(marks) do
            local hl = icon=="" and "DiagnosticError" or (icon=="" or icon=="") and "String" or "Directory"
            api.nvim_buf_add_highlight(buf,ns,hl,row-1,2,2+#icon)
        end
        if icons then
            for i,icon in ipairs(page_icons) do
                local start = i==page and #"› " or 2
                api.nvim_buf_add_highlight(menu,ns,i==page and "Title" or "Directory",i-1,start,start+#icon)
            end
        end
        api.nvim_buf_add_highlight(menu,ns,"Visual",page-1,0,-1)
    end
    active={win=win,nav=nav,root=root,show=show,new=new,close=close}
    for _,b in ipairs({menu,buf}) do
        local function map(key,cb) vim.keymap.set("n",key,guard(cb),{buffer=b,silent=true}) end
        map("q",close)
        map("<Esc>",close)
        map("<C-s>",save)
        map("?",function() guide() end)
        map("<Tab>",function() api.nvim_set_current_win(b==menu and win or nav) end)
        local function activate()
            local row=api.nvim_win_get_cursor(0)[1]
            if b==menu then show(row);api.nvim_set_current_win(win)
            elseif actions[row] then actions[row]() end
        end
        map("<CR>",activate)
        map("<LeftMouse>",function()
            local clicked=fn.getmousepos().winid
            if clicked==nav or clicked==win then
                panel.click(clicked,function()
                    if clicked==nav then show(api.nvim_win_get_cursor(nav)[1]);api.nvim_set_current_win(win)
                    else local action=actions[api.nvim_win_get_cursor(win)[1]];if action then action() end end
                end)
            end
        end)
    end
    show(page)
    api.nvim_set_current_win(win)
    if wizard then new() end
end
return M
