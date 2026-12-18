-- Conservative source check for Qt queued signal arguments, not a C++ compiler.
local M = {}
local ident = "[%a_][%w_]*"
local function trim(s) return (s:gsub("^%s+", ""):gsub("%s+$", "")) end
local function mask(s) return (s:gsub("[^\n]", " ")) end

local function strip(s)
    -- Keep offsets/line numbers; eat comments and ordinary/raw string literals.
    local out, i = {}, 1
    while i <= #s do
        local j = s:find("[/\"']", i)
        if not j then out[#out+1] = s:sub(i); break end
        out[#out+1] = s:sub(i, j-1)
        local c, nextc = s:sub(j,j), s:sub(j+1,j+1)
        local stop
        if c == "/" and nextc == "/" then
            stop = (s:find("\n", j+2, true) or (#s+1))-1
        elseif c == "/" and nextc == "*" then
            local _, e = s:find("*/", j+2, true)
            stop = e or #s
        elseif c == '"' and s:sub(j-1,j-1) == "R" then
            local l = s:find("(", j+1, true)
            local delim = l and s:sub(j+1,l-1)
            if delim and #delim <= 16 and not delim:find("[%s\\()]") then
                local _, e = s:find(")" .. delim .. '"', l+1, true)
                stop = e or #s
            end
        end
        if not stop and (c == '"' or (c == "'" and not (s:sub(j-1,j-1):match("%d") and nextc:match("%d")))) then
            local k = j+1
            while k <= #s and s:sub(k,k) ~= c and s:sub(k,k) ~= "\n" do
                k = k + (s:sub(k,k) == "\\" and 2 or 1)
            end
            stop = k <= #s and s:sub(k,k) == c and k or k-1
        end
        out[#out+1] = stop and mask(s:sub(j,stop)) or c
        i = (stop or j)+1
    end
    return table.concat(out)
end

local function arguments(s)
    -- Keep nested parentheses, lambdas, braced initializers and template commas together.
    local out, start, par, brace, square, angle = {}, 1, 0, 0, 0, 0
    for i = 1,#s do
        local c = s:sub(i,i)
        if c == "(" then par = par+1
        elseif c == ")" then par = par-1
        elseif c == "{" then brace = brace+1
        elseif c == "}" then brace = brace-1
        elseif c == "[" then square = square+1
        elseif c == "]" then square = square-1
        elseif par == 0 and brace == 0 and square == 0 then
            if c == "<" then angle = angle+1
            elseif c == ">" and angle > 0 then angle = angle-1
            elseif c == "," and angle == 0 then
                out[#out+1] = trim(s:sub(start,i-1)); start = i+1
            end
        end
    end
    out[#out+1] = trim(s:sub(start))
    return out
end

local function qualified(name)
    return name:match("^" .. ident .. "$") or
        (name:find("::", 1, true) and not name:gsub("::" .. ident, ""):find("%W")
            and name:gsub("::" .. ident, ""):match("^" .. ident .. "$"))
end

local function param_type(arg, named)
    local t = trim((arg:match("^(.-)%s*=") or arg)):gsub("%s*::%s*", "::")
    if named then t = t:gsub("(&+)%s*" .. ident .. "$", "%1") end
    t = trim((t:gsub("&%s*&?%s*$", "")))
    t = trim((t:gsub("^const%s+", "")))
    if named then
        t = trim((t:gsub("%s+" .. ident .. "$", function(s)
            -- A lone qualifier is not the parameter name.
            return trim(s) == "const" and s or ""
        end)))
    end
    t = trim((t:gsub("^const%s+", ""):gsub("%s+const$", ""):gsub("^struct%s+", ""):gsub("^class%s+", "")))
    t = t:gsub("^::", "")
    return qualified(t) and t or nil
end

local function index_types(code, prefix, index)
    -- Namespace braces are tracked so equal unqualified names are not merged.
    local i = 1
    while i <= #code do
        local a,b,ns,body = code:find("%f[%w_]namespace%s+([%w_:]+)%s*(%b{})", i)
        local part = a and code:sub(i,a-1) or code:sub(i)
        for _, kind in ipairs({ "class", "struct" }) do
            for name in part:gmatch("%f[%w_]" .. kind .. "%s+(" .. ident .. ")%f[^%w_]%s*"
                .. "[^;{}]*{") do
                index[prefix .. name] = true
            end
        end
        if not b then break end
        index_types(body:sub(2,-2), prefix .. ns .. "::", index)
        i = b+1
    end
end

local function class_params(codes, class, signal)
    local found, candidates = nil, 0
    local short = class:match("(" .. ident .. ")$")
    if not short then return nil end
    local matched_classes = 0
    for _, code in ipairs(codes) do
        for _,kind in ipairs({ "class", "struct" }) do
            for body in code:gmatch("%f[%w_]" .. kind .. "%s+" .. short ..
                "%f[^%w_][^;{}]*(%b{})") do
                matched_classes = matched_classes + 1
                -- Access labels delimit the signals section; signal declarations can span lines.
                local flat = body:gsub("Q_SIGNALS%s*:", "signals:")
                flat = flat:gsub("(%f[%w_]public)%s+slots%s*:", "%1:")
                    :gsub("(%f[%w_]protected)%s+slots%s*:", "%1:")
                    :gsub("(%f[%w_]private)%s+slots%s*:", "%1:")
                local labels = {}
                for label,pos in flat:gmatch("(%f[%w_]" .. ident .. ")%s*:%f[^:]()") do
                    if label == "signals" or label == "public" or label == "private" or label == "protected"
                        or label == "slots" or label == "Q_SLOTS" then
                        labels[#labels+1] = { label, pos }
                    end
                end
                for j,label in ipairs(labels) do
                    if label[1] == "signals" then
                        local region = flat:sub(label[2], labels[j+1] and labels[j+1][2]-1 or -1)
                        for params in region:gmatch("%f[%w_]void%s+" .. signal .. "%s*(%b())") do
                            candidates, found = candidates+1, params
                        end
                    end
                end
            end
        end
    end
    if matched_classes == 1 and candidates == 1 then return found end
end

local known = {}
for t in ("bool char wchar_t short int long float double qreal qint8 qint16 qint32 qint64 quint8 quint16 quint32 quint64 "
    .. "QString QByteArray QVariant QStringList QByteArrayList QImage QPixmap QIcon QColor QFont QBrush QPen "
    .. "QPoint QPointF QRect QRectF QSize QSizeF QLine QLineF QDate QTime QDateTime QUrl QUuid QModelIndex"):gmatch("%S+") do
    known[t] = true
end

function M.analyze(source, related)
    local code = strip(source)
    local codes, types, registered, declared = { code }, {}, {}, {}
    for _, content in ipairs(related or {}) do codes[#codes+1] = strip(content) end
    for _, content in ipairs(codes) do
        index_types(content, "", types)
        for t in content:gmatch("%f[%w_]qRegisterMetaType%s*<%s*([%w_:]+)%s*>%s*%(") do
            registered[t:gsub("^::", "")] = true
        end
        for t in content:gmatch("%f[%w_]Q_DECLARE_METATYPE%s*%(%s*([%w_:]+)%s*%)") do
            declared[t:gsub("^::", "")] = true
        end
    end
    local checks, scan, last, row = {}, 1, 1, 1
    while true do
        local a,b,call = code:find("%f[%w_]connect%s*(%b())", scan)
        if not a then break end
        local _, lines = code:sub(last,a-1):gsub("\n","")
        row, last, scan = row+lines, a, b+1
        local args = arguments(call:sub(2,-2))
        local mode = args[5]
        if #args == 5 and (mode:match("^Qt%s*::%s*QueuedConnection$")
            or mode:match("^Qt%s*::%s*BlockingQueuedConnection$")) then
            local sig, params = args[2]:match("^SIGNAL%s*%(%s*(" .. ident .. ")%s*(%b())%s*%)$")
            local named = not sig
            local scope
            if named then
                local class
                class,sig = args[2]:match("^&%s*([%w_:]+)::(" .. ident .. ")$")
                if class then
                    scope = class:match("^(.*)::" .. ident .. "$")
                    params = class_params(codes, class, sig)
                end
            end
            local seen = {}
            for _,arg in ipairs(params and arguments(params:sub(2,-2)) or {}) do
                local t = param_type(arg, named)
                if t and scope and not t:find("::", 1, true) and types[scope.."::"..t] then t = scope.."::"..t end
                if t and types[t] and not known[t] and not registered[t] and not seen[t] then
                    seen[t] = true
                    checks[#checks+1] = { row=row, signal=sig, type=t, declared=declared[t] == true }
                end
            end
        end
    end
    return checks
end

-- Qt prints this exact warning when runtime name lookup has actually failed.
-- Track stream fragments separately and notify only once per type per run.
function M.runtime_watcher(report)
    local tails, seen, count = {}, {}, 0
    return function(stream, chunk)
        if not chunk or chunk == "" or count >= 32 then return end
        local data = (tails[stream] or "") .. chunk
        tails[stream] = (data:match("([^\n]*)$") or ""):sub(-2048)
        for t in data:gmatch("QObject::connect:%s*Cannot queue arguments of type '([^'\r\n]+)'") do
            if #t <= 256 and not seen[t] and count < 32 then
                seen[t], count = true, count+1
                report(t)
            end
        end
    end
end

function M.runtime_message(t)
    local exact = t:gsub("^::", "")
    local example = qualified(exact)
        and ('qRegisterMetaType<%s>("%s");'):format(exact,exact)
        or 'qRegisterMetaType<实际C++类型>("日志中的完整类型名");'
    return ("Qt 运行时未能排队传递 %s。\n"):format(t)
        .. "确认类型定义可拷贝；如果尚未声明，在定义后的头文件加 Q_DECLARE_METATYPE。\n"
        .. "在第一次建立连接前注册一次：\n" .. example
end

function M.instructions(item)
    local t = item.type
    return {
        "Qt 排队连接 · " .. item.signal .. " · " .. t,
        "没有在已扫描的源码里找到显式 qRegisterMetaType；不代表运行时一定没注册。",
        "Qt 5 / 旧式 SIGNAL 宏尤其需要检查；Qt 6 的类型化连接可能自动注册。",
        "",
        item.declared and "已经找到 Q_DECLARE_METATYPE，不需要重复声明。" or
            "① 在类型完整定义后、命名空间外的头文件中加入（若尚未声明）：",
        item.declared and "" or "#include <QMetaType>",
        item.declared and "" or ("Q_DECLARE_METATYPE(" .. t .. ")"),
        "",
        "② 在 main() 或模块初始化中，第一次建立排队连接前注册一次：",
        ('qRegisterMetaType<%s>("%s");'):format(t,t),
        "使用连接参数里的实际限定类型名；若通过别名传递，还要核对运行时使用的名字。",
    }
end

return M
