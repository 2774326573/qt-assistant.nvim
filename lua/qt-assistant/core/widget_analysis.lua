-- Static facts only. No compiler, subprocess, project scripts or file watchers.
local M = {}
local fs, uv = vim.fs, vim.uv or vim.loop
local function short(name)
    return name and name:match("([%w_]+)$")
end

local function index_file(db, path, code, strings)
    local declarations = code:gsub("%f[%w_]struct%f[^%w_]", "class")
    for header, pos in declarations:gmatch("%f[%w_]class%s+([^;{}]+)(){") do
        local left, bases = header:match("^([^:]+):(.+)$")
        if left then
            local name = short(vim.trim(left:gsub("%s+final%s*$", "")))
            if name then
                if declarations:find("paintEvent",1,true) then
                    local body = declarations:match("^%b{}",pos)
                    if body then
                        local spec = require("qt-assistant.core.widget_paint").detect(body,strings,code)
                        if spec then db.painters[name] = spec end
                    end
                end
                db.bases[name] = db.bases[name] or {}
                for base in bases:gmatch("[^,]+") do
                    table.insert(db.bases[name], short(vim.trim(base)))
                end
            end
        end
    end
    -- Resolve simple factories from their return expressions, including auto
    -- return types and wrappers. Conflicting overloads are deliberately skipped.
    local previous, lines = 1, 0
    local functions = code:gsub("%)%s*const%s*{", function(s) return (s:gsub("const", "     ")) end)
    for at, fn, params, body in functions:gmatch("%f[%w_:]()([%a_][%w_:]*)%s*(%b())%s*(%b{})") do
        local key = short(fn)
        if key ~= "if" and key ~= "for" and key ~= "while" and key ~= "switch" then
            local fact
            for result in body:gmatch("%f[%w]return%s+([^;]+);") do
                result = vim.trim(result)
                local var = result:match("^([%w_]+)$")
                if var then
                    result = body:match("%f[%w_]" .. var .. "%s*=%s*([^;]+);") or result
                end
                local kind, args = result:match("^new%s+([%w_:]+)%s*(.*)")
                local delegate = result:match("^([%w_:]+)%s*%(")
                if not kind and not delegate then fact = nil break end
                if fact and (fact.kind ~= short(kind) or fact.delegate ~= short(delegate)) then
                    fact = nil
                    break
                end
                local id = args and args:match("^%(%s*[%w_:]*%s*%(?%s*@(%d+)@")
                local first = args and args:match("^%(%s*([%w_]+)%s*[,)]")
                local slot, i = nil, 0
                for param in params:sub(2,-2):gmatch("[^,]+") do
                    i = i + 1
                    if first and short(vim.trim(param)) == first then slot = i end
                end
                local _, added = code:sub(previous, at - 1):gsub("\n", "")
                previous, lines = at, lines + added
                fact = { kind = short(kind), delegate = short(delegate), path = path,
                    line = lines + 1, text = strings[tonumber(id)], slot = slot }
            end
            if fact then
                if db.factories[key] == nil then
                    db.factories[key] = fact
                else
                    db.factories[key] = false
                end
            end
        end
    end
end

local function root_for(dir)
    for _ = 1, 6 do
        if fs.basename(dir) == "src" then return fs.dirname(dir) end
        if uv.fs_stat(dir .. "/.git") or uv.fs_stat(dir .. "/CMakeLists.txt") then return dir end
        local up = fs.dirname(dir)
        if not up or up == dir then break end
        dir = up
    end
end

function M.project(ctx, code, strings, mask)
    local db = { bases = {}, factories = {}, painters = {} }
    index_file(db, ctx.cpp, code, strings)
    local file = ctx.cpp and uv.fs_realpath(ctx.cpp)
    if not file then
        if ctx.header and ctx.header ~= "" then
            local header, literals = mask(ctx.header)
            index_file(db, ctx.h, header, literals)
        end
        return db
    end
    file = fs.normalize(file)
    local dir = fs.dirname(file)
    local root = root_for(dir) or dir
    db.root = root
    local queue, seen, bytes, probes = {file}, {[file]=true}, 0, 0
    local function enqueue(path)
        if #queue >= 40 or probes >= 320 then return false end
        probes = probes + 1
        path = fs.normalize(path)
        if path:sub(1,#root+1) ~= root .. "/" then return false end
        local real = uv.fs_realpath(path)
        if not real then return false end
        real = fs.normalize(real)
        if real:sub(1,#root+1) ~= root .. "/" then return false end
        if not seen[real] then
            seen[real] = true
            queue[#queue+1] = real
        end
        return true
    end
    local function paired(path)
        local stem = path:gsub("%.[^./]+$", "")
        local header = path:match("%.h%w*$")
        local alt = header and stem:gsub("/include/", "/src/") or stem:gsub("/src/", "/include/")
        for _, ext in ipairs(header and {".cpp",".cc",".cxx"} or {".h",".hpp",".hxx"}) do
            if enqueue(stem .. ext) or (alt ~= stem and enqueue(alt .. ext)) then break end
        end
    end
    local function includes(path, masked, literals)
        for spec in masked:gmatch("#%s*include%s*([^%s]+)") do
            if probes >= 320 or #queue >= 40 then break end
            local rel = literals[tonumber(spec:match("^@(%d+)@$"))] or spec:match("^<([^>]+)>$")
            if rel and rel:match("^[%w_./%-]+%.h%w*$") then
                for _, base in ipairs({fs.dirname(path), root, root.."/src", root.."/include"}) do
                    if enqueue(base .. "/" .. rel) then break end
                end
            end
        end
    end
    paired(file)
    includes(file, code, strings)
    local i = 2
    while i <= #queue and bytes < 1536*1024 do
        local path = queue[i]
        i = i + 1
        local stat = uv.fs_stat(path)
        if stat and stat.type == "file" and stat.size <= 384*1024 then
            bytes = bytes + stat.size
            local buf = vim.fn.bufnr(path)
            local ok, lines
            if buf > 0 and vim.api.nvim_buf_is_loaded(buf) then
                ok, lines = pcall(vim.api.nvim_buf_get_lines, buf, 0, -1, false)
            else
                ok, lines = pcall(vim.fn.readfile, path)
            end
            if ok then
                local masked, literals = mask(table.concat(lines, "\n"))
                index_file(db, path, masked, literals)
                paired(path)
                includes(path, masked, literals)
            end
        end
    end
    return db
end

function M.base(db, kind, seen)
    if not kind then return end
    seen = seen or {}
    if seen[kind] then return end
    seen[kind] = true
    if db.bases[kind] then
        for _, parent in ipairs(db.bases[kind]) do
            local base = M.base(db, parent, seen)
            if base then return base end
        end
    elseif kind:match("^Q") and not vim.tbl_contains({"QObject","QString","QTimer","QThread","QPixmap","QImage"},kind) then
        return kind
    elseif kind:match("Widget$") or kind:match("Button$") or kind:match("Pane$") then
        return kind
    end
end

function M.factory(db, call)
    local fact = db.factories[short(call)]
    for depth = 1, 8 do
        if not fact then return end
        if fact.kind then
            if depth == 1 then return fact end
            -- Wrappers may reorder arguments. Only propagate proven constants.
            return {kind=fact.kind, path=fact.path, line=fact.line, text=fact.text}
        end
        fact = db.factories[fact.delegate]
    end
end

-- Use byte spans in the masked source so reused induction variables do not
-- leak from one loop into the next. Never evaluate source expressions.
function M.loops(code, strings)
    local lists, constants, spans = {}, {}, {}
    for name, body in code:gmatch("([%w_]+)%s*%b[]%s*=%s*(%b{})") do
        lists[name] = body
    end
    for name, body in code:gmatch("([%w_]+)%s*=%s*(%b{})") do lists[name] = body end
    for name, body in code:gmatch("QStringList%s+([%w_]+)%s*(%b{})") do lists[name] = body end
    for name, body in code:gmatch("std::[%w_]+%s*%b<>%s+([%w_]+)%s*(%b{})") do lists[name] = body end
    for name, body in code:gmatch("Q[%w_]+%s*%b<>%s+([%w_]+)%s*(%b{})") do lists[name] = body end
    for name, body in pairs(lists) do
        local values = {}
        for part in body:sub(2,-2):gmatch("[^,]+") do
            local id = part:match("@(%d+)@")
            local value = strings[tonumber(id)] or tonumber(vim.trim(part))
            if not value then values = nil break end
            values[#values+1] = tostring(value)
        end
        lists[name] = values
    end
    for name, value in code:gmatch("const[%w%s_:]*%s+([%w_]+)%s*=%s*(%d+)%s*;") do
        constants[name] = tonumber(value)
    end
    for header, start in code:gmatch("%f[%w_]for%s*(%b())%s*()") do
        local body = code:match("^%b{}", start) or code:match("^[^;]*;", start)
        if body then
            local loop = { first=start, last=start+#body-1 }
            local inside = vim.trim(header:sub(2,-2))
            local var, from, cond, step = inside:match("([%w_]+)%s*=%s*(%d+)%s*;%s*([^;]+);%s*(.+)")
            if var then
                loop.var = var
                local op, limit = cond:match("^" .. var .. "%s*([<>]=?)%s*(.-)%s*$")
                local key = limit and (limit:match("^([%w_]+)%.size%(%)$") or limit:match("^([%w_]+)%.count%(%)$"))
                key = key or (limit and limit:match("^std::size%(([%w_]+)%)$"))
                local stop = tonumber(limit) or constants[limit] or (lists[key] and #lists[key])
                step = step:gsub("%s+", "")
                local delta = tonumber(step:match("^"..var.."%+=(%d+)$"))
                if step == "++"..var or step == var.."++" then delta = 1 end
                if step == "--"..var or step == var.."--" then delta = -1 end
                local decrease = tonumber(step:match("^"..var.."%-=(%d+)$"))
                if decrease then delta = -decrease end
                if stop and delta and delta ~= 0 and ((delta>0) == (op:sub(1,1)=="<")) then
                    local distance = (stop-tonumber(from)) * (delta>0 and 1 or -1)
                    loop.count = math.max(0,math.ceil((distance+(#op==2 and 1 or 0))/math.abs(delta)))
                    loop.from, loop.step = tonumber(from), delta
                end
            else
                loop.var, loop.range = inside:match("([%w_]+)%s*:%s*([%w_]+)%s*$")
                if lists[loop.range] then loop.count = #lists[loop.range] end
            end
            spans[#spans+1] = loop
        end
    end
    return function(pos, node, arg)
        local factors, dimensions = {}, {}
        for _, loop in ipairs(spans) do
            if pos >= loop.first and pos <= loop.last then
                dimensions[#dimensions+1] = loop
                factors[#factors+1] = loop.count or "?"
                local key, index = arg:match("^%s*([%w_]+)%s*%[%s*([%w_]+)%s*%]")
                if not key then key,index = arg:match("^%s*([%w_]+)%.at%(%s*([%w_]+)%s*%)") end
                if loop.range and vim.trim(arg) == loop.var then key,index = loop.range,loop.var end
                if lists[key] and index == loop.var and loop.count and loop.count > 0 and loop.count <= 32 then
                    local labels = {}
                    for i = 0,loop.count-1 do
                        local value = lists[key][(loop.from or 0)+i*(loop.step or 1)+1]
                        if not value then break end
                        labels[#labels+1] = value
                    end
                    if #labels == loop.count then
                        node.labels = labels
                        node.label_start, node.label_step = loop.from or 0, loop.step or 1
                    end
                end
            end
        end
        if #factors > 0 and not node.dimensions then
            node.repetitions = table.concat(factors," × ")
            node.dimensions, node.lists, node.argument = dimensions, lists, arg
        end
    end
end

return M
