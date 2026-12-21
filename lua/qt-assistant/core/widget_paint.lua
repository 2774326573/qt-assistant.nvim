-- Recognize drawing idioms in already masked C++. Never load or execute project code.
local M = {}
local uv = vim.uv or vim.loop

local function rgb(args)
    local r,g,b = args:match("^%(%s*(%w+)%s*,%s*(%w+)%s*,%s*(%w+)%s*%)$")
    r,g,b = tonumber(r),tonumber(g),tonumber(b)
    if r and g and b and math.max(r,g,b) <= 255 then return ("#%02x%02x%02x"):format(r,g,b) end
end

function M.detect(body, literals, code)
    local event = body:match("paintEvent%s*%b()%s*[%w%s]*(%b{})")
    if not event or not event:find("drawRect") or not event:find("fillRect") then return end
    local cell = tonumber(event:match("kCell%s*=%s*(%d+)"))
    if not cell or cell < 2 or cell > 512 or not event:find("%%%s*2") then return end
    local spec = {type="checker",cell=cell}
    for key,a,b in event:gmatch("QColor%s+([%w_]+)%s*=%s*[%w_]+%s*%?%s*QColor(%b())%s*:%s*QColor(%b())") do
        local dark,light = rgb(a),rgb(b)
        if dark and light then spec[key] = {light,dark} end
    end
    if not spec.light or not spec.shade then return end
    local a,b = event:match("QPixmap%s+[%w_]+%s*%(%s*QString%s*%(%s*[%w_]+%s*%?%s*@(%d+)@%s*:%s*@(%d+)@")
    spec.logos = {literals[tonumber(b)],literals[tonumber(a)]}
    spec.message = literals[tonumber(event:match("drawText%s*%([^;]-QStringLiteral%s*%(@(%d+)@"))] or ""
    spec.overlay = event:find("paint_compact_overlay",1,true) ~= nil
    spec.gap = tonumber(code:match("kOverlayBadgeGap%s*=%s*(%d+)"))
    spec.delta = tonumber(code:match("kOverlayBadgeFontDelta%s*=%s*(%d+)"))
    return spec
end

local function local_file(root,path,limit)
    local real = uv.fs_realpath(path)
    if not real then return end
    real = vim.fs.normalize(real)
    if real:sub(1,#root+1) ~= root.."/" then return end
    local st = uv.fs_stat(real)
    if st and st.type=="file" and st.size<=limit then return real end
end

-- Resolve only explicitly referenced PNG aliases inside the current project.
local function resources(root, names)
    local found, budget = {}, 4096
    if not root or not names[1] then return found end
    local pending = {}
    local function scan(dir, depth)
        local entries = uv.fs_scandir(dir)
        if not entries then return end
        while budget>0 do
            local name,kind = uv.fs_scandir_next(entries)
            if not name then return end
            budget = budget-1
            local path = dir.."/"..name
            if kind=="directory" and depth>0 then
                pending[#pending+1] = {path,depth-1}
            elseif name:match("%.qrc$") and local_file(root,path,512*1024) then
                local ok,rows = pcall(vim.fn.readfile,path)
                if ok then
                    local xml = table.concat(rows,"\n"):gsub("<!%-%-.-%-%->","")
                    for attrs,body in xml:gmatch("<qresource([^>]*)>(.-)</qresource>") do
                        local prefix = attrs:match('prefix="([^"]+)"') or ""
                        for meta,rel in body:gmatch("<file([^>]*)>(.-)</file>") do
                            rel = vim.trim(rel)
                            local alias = meta:match('alias="([^"]+)"') or rel
                            local url = (":/"..prefix.."/"..alias):gsub("/+","/")
                            for _, ref in ipairs(names) do
                                if url==ref and rel:match("^[%w_./%- ]+%.png$") then
                                    local normalized = vim.fs.normalize(dir.."/"..rel)
                                    if normalized:sub(1,#root+1)==root.."/" then
                                        found[ref] = local_file(root,normalized,8*1024*1024)
                                    end
                                end
                            end
                        end
                    end
                end
            end
            if found[names[1]] and found[names[2]] then return end
        end
    end
    for _, sub in ipairs({"/res","/resources",""}) do
        scan(root..sub,sub=="" and 0 or 3)
        if found[names[1]] and found[names[2]] then break end
    end
    for _,entry in ipairs(pending) do
        if budget<=0 or (found[names[1]] and found[names[2]]) then break end
        scan(entry[1],entry[2])
    end
    return found
end

function M.prepare(view)
    local loaded = {}
    for _,n in ipairs(view) do
        local spec = n.paint
        if spec then
            if not loaded[spec] then
                spec.files = resources(n.project_root,spec.logos)
                loaded[spec] = true
            end
            n.bindings = vim.tbl_extend("force",{},n.bindings or {},{dark="dark"})
            if n.props.dark ~= "true" and n.props.dark ~= "false" then n.props.dark = n.initial_dark end
            n.props.message = spec.message
            n.bindings.message = "canvas.message"
            if spec.overlay then
                n.props.compactOverlay = "false"
                for _,key in ipairs({"compactOverlay","identity","status","statusColor","badge","badgeColor",
                    "ok","ng","total","yield"}) do
                    n.bindings[key] = "overlay."..key
                end
            end
        end
    end
end

return M
