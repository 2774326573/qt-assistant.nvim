local root=vim.fn.fnamemodify(debug.getinfo(1,"S").source:sub(2),":p:h:h:h:h")
local types={
    values="配置值",paths="文件或目录路径",keyvalues="键值配置",groups="分组配置",
    dictionary="字典配置",script="生命周期回调",custom="项目配置接口",
    scope="打开定义作用域",["end"]="结束定义作用域",task="任务配置",
    builtin="解释器内置指令",api="脚本库函数",method="构建目标对象方法",
    sandbox="沙箱函数",qt="Qt SDK 宏或函数",
}
local descriptions={
    set_version="指定版本号。",set_configvar="设置配置文件模板中的替换变量。",
    add_configfiles="添加参与配置替换的文件模板。",set_configdir="设置配置文件输出目录。",
    set_project="指定项目名称。",set_xmakever="声明项目要求的最低 Xmake 版本。",
    set_policy="为指定策略设置值。",set_runtimes="选择编译和链接用的运行时库。",
    add_tests="为目标注册测试。",add_syslinks="链接系统库。",
    add_toolchains="指定目标工具链。",set_toolchains="指定目标工具链。",
    is_plat="判断当前目标平台。",is_mode="判断构建模式。",is_arch="判断目标架构。",
    import="在脚本上下文加载模块。",add_repositories="增加包仓库来源。",
    set_symbols="配置调试符号。",set_optimize="设置编译优化等级。",
    on_build="自定义构建动作，使用前确认是否需要保留默认构建步骤。",
}
return function(add,groups)
    local known={}
    for label,items in pairs(groups) do
        for _,item in ipairs(items) do known[item.name]=item end
    end
    for _,lib in ipairs({"xmake","qt"}) do
        local path=root.."/docs/"..lib.."-api.txt"
        for _,row in ipairs(vim.fn.readfile(path)) do
            local kind,key,params=row:match("^([%w_]+)|([^|]+)|?(.*)$")
            local scope,name=key:match("^(%w+)%.(.+)$")
            if not name or kind=="api" then scope,name=nil,key end
            if lib=="qt" then name=name:lower() end
            local item=known[name]
            if not item then
                local label=lib=="qt" and "Qt · SDK" or "Xmake · "..(types[kind] or kind)
                local syntax=name.."(...)"
                if kind=="method" then syntax=name.."("..params..")"
                elseif kind=="qt" then syntax=name.."("..params.." ...)"
                elseif kind=="scope" then syntax=name..'("name")'
                elseif kind=="end" then syntax=name.."()" end
                local desc=(descriptions[name] or "")..(types[kind] or kind)
                if kind=="script" then
                    local phase=({before="执行前",after="执行后",on="执行时"})[name:match("^(%a+)_")]
                    if phase then desc=desc.." · "..name:gsub("^%a+_","").." "..phase end
                end
                item=add(label,name,desc,syntax)
                item.generated=true
                known[name]=item
            end
            if scope then
                item.scopes=item.scopes or {}
                if not vim.tbl_contains(item.scopes,scope) then table.insert(item.scopes,scope) end
            end
        end
    end
    for _,item in pairs(known) do
        if item.scopes then
            table.sort(item.scopes)
            item.description=item.description.."  适用范围  "..table.concat(item.scopes," / ")
        end
    end
end
