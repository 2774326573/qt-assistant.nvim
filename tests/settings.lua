local api,fn=vim.api,vim.fn
local P=require("qt-assistant.core.profiles")
local path=P.path
local config=require("qt-assistant.core.config").get()
local root=config.project_root
local tmp=fn.tempname()
local select,input,confirm=vim.ui.select,vim.ui.input,fn.confirm
local function press(key)
    local f=fn.maparg(key,"n",false,true).callback
    assert(f,"missing "..key)
    f()
end
local function test()
    fn.mkdir(tmp,"p")
    config.project_root=tmp
    assert(path(tmp)~=path(tmp.."/other"))
    P.path=function() return tmp.."/profiles.json" end
    local p=P.new(tmp,"demo")
    assert(not P.default_build(tmp))
    p.system="cmake"
    p.target="app"
    p.env='{"SDK":"with spaces"}'
    local steps,env=P.plan(tmp,p)
    assert(steps[2].argv[7]=="app" and env.SDK=="with spaces")
    p.system="xmake"
    assert(P.plan(tmp,p)[2].argv[3]=="app")
    p.system="qmake"
    p.target="app.pro"
    assert(P.plan(tmp,p)[1].argv[2]==tmp.."/app.pro")
    p.system="script"
    p.script="tools/build.ps1"
    p.args='["-Mode","{mode}","two words"]'
    local argv=P.plan(tmp,p)[1].argv
    assert(argv[#argv-1]=="release" and argv[#argv]=="two words")
    assert(not pcall(P.save,tmp,{version=1,items={p,p}}))
    P.save(tmp,{version=1,items={p},default=p.name})
    assert(vim.deep_equal(P.load(tmp).items[1],p))
    local old=P.build
    local called
    P.build=function(_,item) called=item.mode end
    vim.cmd("QtBuild Debug")
    P.build=old
    assert(called=="Debug" and P.load(tmp).items[1].mode=="Release")
    local origin=api.nvim_get_current_win()
    local count=fn.tabpagenr("$")
    vim.cmd("QtSettings")
    assert(fn.tabpagenr("$")==count and api.nvim_win_get_config(0).relative=="editor")
    local content=api.nvim_get_current_win()
    local columns=vim.o.columns
    vim.o.columns=86
    api.nvim_exec_autocmds("VimResized",{})
    assert(api.nvim_win_get_width(content)<70)
    vim.o.columns=columns
    api.nvim_exec_autocmds("VimResized",{})
    press("<Tab>")
    local left=api.nvim_get_current_win()
    press("<Tab>")
    local mouse=fn.getmousepos
    fn.getmousepos=function() return {winid=left,line=5} end
    press("<LeftMouse>")
    fn.getmousepos=mouse
    assert(fn.getline(1):find("多版本管理",1,true))
    press("?")
    assert(vim.b.qt_guide)
    press("<Esc>")
    assert(api.nvim_get_current_win()==content)
    for i=1,12 do
        press("<Tab>")
        api.nvim_win_set_cursor(0,{i,0})
        press("<CR>")
        assert(api.nvim_get_current_win()==content)
        assert(fn.getline(1):find("Qt Assistant",1,true))
    end
    vim.cmd("QtWizard")
    press("<Esc>")
    assert(api.nvim_get_current_win()==content)
    fn.confirm=function() return 1 end
    vim.cmd("QtWizard")
    assert(vim.bo.filetype=="qt_assistant_prompt")
    api.nvim_buf_set_lines(0,0,-1,false,{"second"})
    press("<CR>")
    press("<CR>")
    press("<CR>")
    assert(fn.getline(3):find("second",1,true))
    press("<C-s>")
    assert(#P.load(tmp).items==2)
    vim.cmd("QtProfiles")
    assert(fn.getline(1):find("多版本管理",1,true))
    press("<Esc>")
    assert(api.nvim_get_current_win()==origin)
    vim.cmd("QtHelp")
    press("g?")
    assert(vim.b.qt_guide and api.nvim_win_get_config(0).relative=="editor")
    for _,topic in ipairs(fn.getcompletion("QtGuide ","cmdline")) do
        vim.cmd("QtGuide "..topic)
        assert(fn.getline("."):find("## "..topic,1,true))
    end
    vim.cmd("QtGuide cmake")
    assert(fn.search("^"..string.rep(string.char(96),3).."cmake")>0)
    local reg=fn.getreginfo('"')
    press("yc")
    local copied=fn.getreg('"')
    fn.setreg('"',reg)
    assert(copied:find("cmake_minimum_required",1,true))
    vim.cmd("close")
end
local ok,err=xpcall(test,debug.traceback)
P.path=path
config.project_root=root
vim.ui.select,vim.ui.input,fn.confirm=select,input,confirm
fn.delete(tmp.."/profiles.json")
fn.delete(tmp,"d")
assert(ok,err)
