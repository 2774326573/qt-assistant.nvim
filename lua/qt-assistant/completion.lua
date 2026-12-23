local M={}
local cache={}
function M.new() return setmetatable({},{__index=M}) end

function M.system(buf)
    local path=vim.api.nvim_buf_get_name(buf):gsub("\\","/")
    if path:match("/CMakeLists%.txt$") or path:match("%.cmake$") then return "cmake" end
    if path:match("/xmake%.lua$") or (path:match("/mk/.*%.lua$")
        and vim.fn.findfile("xmake.lua",vim.fn.fnamemodify(path,":h")..";")~="") then
        return "xmake"
    end
end

function M:enabled() return M.system(0)~=nil end
function M:get_trigger_characters() return {".",":","$"} end

local function list(system,prefix)
    local key=system..prefix
    if cache[key] then return cache[key] end
    local ref=require("qt-assistant.core.reference")
    local result={}
    for _,lib in ipairs(system=="cmake" and {"cmake","qt"} or {"xmake"}) do
        for _,item in ipairs(ref.list(lib)) do
            local owner=item.name:match("^([%w_]+[.:])") or ""
            if owner==prefix then
                local label=item.name:sub(#owner+1)
                local doc=item.description and (item.description.."\n\n"..item.example) or item.group
                table.insert(result,{label=label,kind=(item.category or item.kind)=="variable" and 6 or 3,
                    detail=item.group,documentation={kind="plaintext",value=doc}})
            end
        end
    end
    if #result>0 then cache[key]=result end
    return result
end

function M:get_completions(ctx,callback)
    local system=M.system(ctx.bufnr or 0)
    local left=ctx.line:sub(1,ctx.cursor[2])
    local prefix=""
    if system=="xmake" then
        prefix=left:match("([%w_]+[.:])[%w_]*$") or ""
        if prefix:sub(-1)==":" then prefix="target:" end
    end
    callback({items=system and list(system,prefix) or {},is_incomplete_forward=false,is_incomplete_backward=false})
end
return M
