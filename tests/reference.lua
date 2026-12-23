local ref=require("qt-assistant.core.reference")
local ui=require("qt-assistant.ui.reference")
local api,fn=vim.api,vim.fn
local count
local reg=fn.getreginfo('"')
local function press(key) fn.maparg(key,"n",false,true).callback() end
local function check()
    for _,kind in ipairs({"xmake","qt"}) do
        for _,item in ipairs(ref.list(kind)) do
            assert(item.example and item.description)
            assert(ref.find(item.name)==item)
            if kind=="xmake" then
                assert(item.lines and #item.lines>=4,item.name)
                assert(item.lines[1]:find("→",1,true),item.name)
                assert(item.description:match("[\228-\233]"),item.name)
            end
        end
    end
    local showmenu=assert(ref.find("set_showmenu","xmake"))
    assert(showmenu.lines[1]=="set_showmenu(enabled: boolean) → nil")
    assert(showmenu.example:find("set_showmenu(true)",1,true))
    local luals=require("qt-assistant.core.xmake_docs.luals")
    local stubdir=fn.tempname().."/xmake-luals-zh"
    assert(luals.ensure(stubdir)==vim.fs.normalize(stubdir))
    for _,fname in ipairs({"types.lua","globals.lua","target.lua","stdlib.lua"}) do
        local chunk,err=loadfile(stubdir.."/"..fname)
        assert(chunk,fname..": "..tostring(err))
    end
    local globals_text=table.concat(fn.readfile(stubdir.."/globals.lua"),"\n")
    assert(globals_text:find("控制配置菜单中是否显示当前选项",1,true))
    assert(globals_text:find("function set_showmenu(enabled) end",1,true))
    fn.delete(stubdir,"rf")
    for _,name in ipairs({"add_frameworks","os.mkdir","target:dep","qt5_add_translation"}) do
        local item=assert(ref.find(name))
        assert(not item.generated and item.example:find(name,1,true) or name=="target:dep" and item.example:find(":dep",1,true))
    end
    if fn.executable("cmake")==1 then
        local linker=assert(ref.find("target_link_libraries","cmake"))
        assert(linker.example:find("Qt6::Widgets",1,true))
        assert(table.concat(ref.lines(linker),"\n"):find("本机 CMake 手册",1,true))
        for _,key in ipairs({"function","macro","add_executable","CMAKE_SOURCE_DIR","TARGET_FILE"}) do
            assert(#ref.lines(assert(ref.find(key,"cmake"),key))>1)
        end
    end
    vim.cmd("enew")
    local buf=api.nvim_get_current_buf()
    api.nvim_buf_set_name(buf,fn.tempname().."/xmake.lua")
    api.nvim_buf_set_lines(buf,0,-1,false,{'add_deps("common")',"t:targetfile()"})
    ui.attach(buf)
    local source=require("qt-assistant.completion").new()
    local function has(line,word)
        local found=false
        source:get_completions({bufnr=buf,line=line,cursor={1,#line}},function(result)
            for _,item in ipairs(result.items) do if item.label==word then found=true end end
        end)
        assert(found,line.." -> "..word)
    end
    has("incl","includes")
    has("set_ver","set_version")
    has("target:tar","targetfile")
    has("os.i","isfile")
    has("path.j","join")
    assert(ref.find("QT5_ADD_TRANSLATION","cmake"))
    api.nvim_win_set_cursor(0,{1,3})
    count=#api.nvim_list_wins()
    press("K")
    assert(api.nvim_win_get_config(0).relative=="editor")
    press("<CR>")
    press("y")
    assert(fn.getreg('"'):find("add_deps",1,true))
    press("q")
    api.nvim_win_set_cursor(0,{2,5})
    assert(ui.word()=="target:targetfile")
    local fallback=0
    vim.keymap.set("n","K",function() fallback=fallback+1 end,{buffer=buf,desc="Hover"})
    ui.attach(buf)
    ui.attach(buf)
    api.nvim_buf_set_lines(buf,0,-1,false,{'includes("mk/common.lua")',"custom_symbol"})
    api.nvim_win_set_cursor(0,{1,4})
    press("K")
    assert(fn.getline(1):find("Xmake",1,true))
    press("q")
    api.nvim_win_set_cursor(0,{2,3})
    press("K")
    assert(fallback==1)
    assert(#api.nvim_list_wins()==count)
    api.nvim_buf_delete(buf,{force=true})
end
local ok,err=xpcall(check,debug.traceback)
fn.setreg('"',reg)
assert(ok,err)
