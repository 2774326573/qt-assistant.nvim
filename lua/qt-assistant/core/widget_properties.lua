-- Shared catalog and typed .ui / C++ property codecs. The snapshot is generated
-- by scripts/qt_properties.py; no Qt/Python process is started by the editor.
local M = {}
local path = vim.fs.dirname(debug.getinfo(1, "S").source:sub(2))
local db = vim.json.decode(table.concat(vim.fn.readfile(path .. "/qt_properties.json"), "\n"))
M.classes = db.classes
M.choices = db.keys
local special = {
    isWrapping = "setWrapping",
    showDropIndicator = "setDropIndicatorShown",
    showGroupSeparator = "setGroupSeparatorShown",
}
local names = {
    text = "文本",
    title = "标题",
    toolTip = "工具提示",
    enabled = "启用",
    visible = "可见",
    readOnly = "只读",
    placeholderText = "占位文字",
    maxLength = "最大长度",
    echoMode = "回显模式",
    inputMask = "输入掩码",
    clearButtonEnabled = "清除按钮",
    minimum = "最小值",
    maximum = "最大值",
    value = "当前值",
    singleStep = "步长",
    prefix = "前缀",
    suffix = "后缀",
    minimumSize = "最小尺寸",
    maximumSize = "最大尺寸",
    sizePolicy = "尺寸策略",
    geometry = "位置和尺寸",
    font = "字体",
    palette = "调色板",
    styleSheet = "样式表",
    alignment = "对齐",
    icon = "图标",
    iconSize = "图标大小",
    pixmap = "图片",
    wordWrap = "自动换行",
    checked = "选中",
    checkable = "可选中",
    shortcut = "快捷键",
    currentIndex = "当前索引",
    editable = "可编辑",
    contentsMargins = "布局边距",
    spacing = "间距",
    horizontalSpacing = "水平间距",
    verticalSpacing = "垂直间距",
    windowTitle = "窗口标题",
    rowCount = "行数",
    columnCount = "列数",
    orientation = "方向",
    items = "选项列表",
    horizontalHeaderLabels = "水平表头",
    verticalHeaderLabels = "垂直表头",
    headerLabels = "树表头",
}
local hints = {
    QSize = "宽x高",
    QRect = "x,y 宽x高",
    QMargins = "左,上,右,下",
    QFont = "字体,字号,粗体,斜体  例 Arial,12,true,false",
    QSizePolicy = "水平,垂直,水平拉伸,垂直拉伸  例 Expanding,Preferred,0,0",
    QPalette = "例 Window=#202020,WindowText=#ffffff",
    QDate = "yyyy-MM-dd",
    QTime = "HH:mm:ss",
    QDateTime = "yyyy-MM-dd HH:mm:ss",
    QLocale = "例 Chinese,China",
    QTimeZone = "例 Asia/Shanghai",
    QStringList = 'JSON 数组，如 ["一","二"]',
    QPixmap = "资源或文件路径",
    QIcon = "资源或文件路径",
}
local newer = {
    accessibleIdentifier = "6.9",
    labelDrawingMode = "6.9",
    updateThreshold = "6.9",
    supportedDragActions = "6.10",
    horizontalSizeConstraint = "6.10",
    verticalSizeConstraint = "6.10",
    timeZone = "6.7",
    markdown = "5.14",
}
local order = {
    checkable = 1,
    editable = 1,
    minimum = 2,
    maximum = 3,
    items = 4,
    columnCount = 4,
    rowCount = 4,
    currentIndex = 8,
    value = 8,
    checked = 8,
}
function M.sorted(changes)
    local keys = vim.tbl_keys(changes)
    table.sort(keys, function(a, b)
        local x, y = order[a] or 5, order[b] or 5
        if x == y then
            return a < b
        end
        return x < y
    end)
    return keys
end
local caches = {}
function M.schema(kind)
    if caches[kind] then
        return caches[kind]
    end
    local defs = {}
    local function add(key, typ, base)
        if defs[key] then
            return
        end
        defs[key] = {
            name = key,
            type = typ,
            group = base,
            caption = names[key],
            enum = db.enums[typ],
            flags = typ:match("^QFlags") ~= nil,
            hint = hints[typ],
            version = newer[key],
            setter = special[key] or "set" .. key:sub(1, 1):upper() .. key:sub(2),
        }
    end
    for _, base in ipairs(db.classes[kind] or { kind:match("Layout$") and "QLayout" or "QWidget" }) do
        for key, typ in pairs(db.bases[base]) do
            add(key, typ, base)
        end
    end
    if kind == "QGridLayout" then
        add("horizontalSpacing", "int", kind)
        add("verticalSpacing", "int", kind)
    end
    local function list(name)
        add(name, "QStringList", kind)
        defs[name].list = true
    end
    if kind == "QComboBox" or kind == "QListWidget" then
        list("items")
        defs.items.setter = "addItems"
    elseif kind == "QTableWidget" then
        list("horizontalHeaderLabels")
        list("verticalHeaderLabels")
    elseif kind == "QTreeWidget" then
        list("headerLabels")
    end
    caches[kind] = defs
    return defs
end
local function esc(s)
    return (s:gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"):gsub("\r", "&#13;"):gsub("\n", "&#10;"))
end
local function unesc(s)
    return (
        s:gsub("&#10;", "\n")
            :gsub("&#13;", "\r")
            :gsub("&lt;", "<")
            :gsub("&gt;", ">")
            :gsub("&quot;", '"')
            :gsub("&apos;", "'")
            :gsub("&amp;", "&")
    )
end
local function quote(s)
    return '"' .. s:gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\r", "\\r"):gsub("\n", "\\n"):gsub("\t", "\\t") .. '"'
end
local function tag(name, v)
    return "<" .. name .. ">" .. v .. "</" .. name .. ">"
end
local function split(s, sep)
    local out = vim.split(s, sep or ",", { plain = true })
    return vim.tbl_map(vim.trim, out)
end
local function check(ok, msg)
    if not ok then
        error(msg or "属性值格式不正确", 0)
    end
end
local function integer(v, lo, hi)
    local n = tonumber(v)
    check(
        v and v:match("^%-?%d+$") and n >= (lo or -2147483648) and n <= (hi or 2147483647),
        "需要范围内的整数"
    )
    return ("%.0f"):format(n)
end
local function boolean(v)
    check(v == "true" or v == "false", "请输入 true 或 false")
    return v
end
local function member(values, v)
    check(vim.tbl_contains(values, v), "无效选项 " .. tostring(v))
    return v
end
local limits = {
    maxLength = { 0 },
    rowCount = { 0 },
    columnCount = { 0 },
    maxCount = { 0 },
    maxVisibleItems = { 0 },
    displayIntegerBase = { 2, 36 },
    singleStep = { 0 },
    decimals = { 0, 323 },
    currentIndex = { -1 },
    currentRow = { -1 },
    minimumContentsLength = { 0 },
    maximumBlockCount = { 0 },
}
local function encode(d, v)
    local typ, key = d.type, d.name
    if typ == "QString" or typ == "QKeySequence" then
        local cpp = (key == "styleSheet" and "QStringLiteral" or "tr") .. "(" .. quote(v) .. ")"
        if typ == "QKeySequence" then
            cpp = "QKeySequence(" .. cpp .. ")"
        end
        return tag("string", esc(v)), cpp
    elseif typ == "bool" then
        return tag("bool", boolean(v)), v
    elseif typ == "int" then
        v = integer(v, unpack(limits[key] or {}))
        return tag("number", v), v
    elseif typ == "double" then
        local n = tonumber(v)
        check(n and n == n and math.abs(n) < math.huge and v:match("^[%d%.eE%+%-]+$"), "需要有限数字")
        v = ("%.16g"):format(n)
        return tag("double", v), v
    elseif d.enum then
        local values = split(v, "|")
        check(d.flags or #values == 1, "该属性只支持单选")
        for i, name in ipairs(values) do
            if not name:find("::", 1, true) then
                name = d.enum[1]:match("^(.-::)") .. name
            end
            values[i] = member(d.enum, name)
        end
        local s = table.concat(values, "|")
        if typ == "QCursor" then
            return tag("cursorShape", s:sub(5)), "QCursor(" .. s .. ")"
        end
        return tag(d.flags and "set" or "enum", s), s
    elseif typ == "QRect" or typ == "QSize" then
        local x, y, w, h
        v = v:gsub("×", "x")
        if typ == "QRect" then
            x, y, w, h = v:match("^%s*(%-?%d+)%s*,%s*(%-?%d+)[,%s]+(%d+)%s*[Xx,]%s*(%d+)%s*$")
            x, y = integer(x), integer(y)
        else
            w, h = v:match("^%s*(%-?%d+)%s*[xX,]%s*(%-?%d+)%s*$")
        end
        local low = (key == "gridSize" or key == "iconSize") and -1 or 0
        w, h = integer(w, low, 16777215), integer(h, low, 16777215)
        local size = tag("width", w) .. tag("height", h)
        if x then
            return tag("rect", tag("x", x) .. tag("y", y) .. size), table.concat({ x, y, w, h }, ", ")
        end
        return tag("size", size), "QSize(" .. w .. ", " .. h .. ")"
    elseif typ == "QMargins" then
        local args = split(v)
        check(#args == 4, d.hint)
        for i, n in ipairs(args) do
            args[i] = integer(n, -1, 16777215)
        end
        return nil, table.concat(args, ", ")
    elseif typ == "QSizePolicy" then
        local a = split(v)
        check(#a == 2 or #a == 4, d.hint)
        for i = 1, 2 do
            member(db.keys.Policy, a[i])
        end
        local h, t = integer(a[3] or "0", 0, 255), integer(a[4] or "0", 0, 255)
        local xml = ('<sizepolicy hsizetype="%s" vsizetype="%s"><horstretch>%s</horstretch><verstretch>%s</verstretch></sizepolicy>'):format(
            a[1],
            a[2],
            h,
            t
        )
        local cpp = ("QSizePolicy(QSizePolicy::%s, QSizePolicy::%s)"):format(a[1], a[2])
        if h ~= "0" or t ~= "0" then
            cpp = ("[]{ auto p = %s; p.setHorizontalStretch(%s); p.setVerticalStretch(%s); return p; }()"):format(
                cpp,
                h,
                t
            )
        end
        return xml, cpp
    elseif typ == "QFont" then
        local a = split(v)
        check(#a >= 2 and #a <= 4 and a[1] ~= "", d.hint)
        local size = integer(a[2], 1, 4096)
        local bold, italic = boolean(a[3] or "false"), boolean(a[4] or "false")
        return tag(
            "font",
            tag("family", esc(a[1])) .. tag("pointsize", size) .. tag("bold", bold) .. tag("italic", italic)
        ),
            ("QFont(QStringLiteral(%s), %s, QFont::%s, %s)"):format(
                quote(a[1]),
                size,
                bold == "true" and "Bold" or "Normal",
                italic
            )
    elseif typ == "QPalette" then
        local roles, code = {}, {}
        for _, part in ipairs(split(v)) do
            local role, color = part:match("^(%w+)%s*=%s*#(%x%x%x%x%x%x)$")
            member(db.keys.ColorRole, role)
            check(role ~= "NoRole" and role ~= "NColorRoles")
            local rgb = {}
            for i, name in ipairs({ "red", "green", "blue" }) do
                rgb[i] = tag(name, tonumber(color:sub(i * 2 - 1, i * 2), 16))
            end
            table.insert(
                roles,
                ('<colorrole role="%s"><brush brushstyle="SolidPattern"><color alpha="255">%s</color></brush></colorrole>'):format(
                    role,
                    table.concat(rgb)
                )
            )
            table.insert(code, ('p.setColor(QPalette::%s, QColor("#%s"));'):format(role, color))
        end
        local xml = table.concat(roles)
        return tag("palette", tag("active", xml) .. tag("inactive", xml) .. tag("disabled", xml)),
            "[]{ QPalette p; " .. table.concat(code, " ") .. " return p; }()"
    elseif typ == "QPixmap" or typ == "QIcon" then
        return tag(typ == "QIcon" and "iconset" or "pixmap", esc(v)), typ .. "(QStringLiteral(" .. quote(v) .. "))"
    elseif typ == "QUrl" then
        return tag("url", tag("string", esc(v))), "QUrl(QStringLiteral(" .. quote(v) .. "))"
    elseif typ == "QStringList" then
        local ok, items = pcall(vim.json.decode, v)
        check(ok and type(items) == "table" and v:match("^%s*%["), d.hint)
        local xml, cpp = {}, {}
        for i, s in ipairs(items) do
            check(type(s) == "string", d.hint)
            xml[i] = tag("string", esc(s))
            cpp[i] = "tr(" .. quote(s) .. ")"
        end
        return tag("stringlist", table.concat(xml)), "QStringList{" .. table.concat(cpp, ", ") .. "}"
    elseif typ == "QLocale" then
        local a = split(v)
        check(#a == 2, d.hint)
        member(db.keys.Language, a[1])
        member(db.keys.Country, a[2])
        return ('<locale language="%s" country="%s"/>'):format(a[1], a[2]),
            ("QLocale(QLocale::%s, QLocale::%s)"):format(a[1], a[2])
    elseif typ == "QTimeZone" then
        check(v:match("^[%w%+_/%-]+$"), d.hint)
        return nil, "QTimeZone(" .. quote(v) .. ")"
    elseif typ == "QTime" or typ == "QDate" or typ == "QDateTime" then
        local date, time = v:match("^(%S+) (%S+)$")
        local xml, cpp = {}, {}
        if typ ~= "QTime" then
            local y, m, day = (date or v):match("^(%d%d%d%d)%-(%d%d)%-(%d%d)$")
            y, m, day = tonumber(y), tonumber(m), tonumber(day)
            check(y and y > 0 and m >= 1 and m <= 12, d.hint)
            local leap = y % 4 == 0 and (y % 100 ~= 0 or y % 400 == 0)
            check(day > 0 and day <= ({ 31, leap and 29 or 28, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31 })[m], d.hint)
            table.insert(xml, tag("year", y) .. tag("month", m) .. tag("day", day))
            table.insert(cpp, ("QDate(%d, %d, %d)"):format(y, m, day))
        end
        if typ ~= "QDate" then
            local h, m, s = (time or v):match("^(%d%d):(%d%d):(%d%d)$")
            h, m, s = tonumber(h), tonumber(m), tonumber(s)
            check(h and h < 24 and m < 60 and s < 60, d.hint)
            table.insert(xml, tag("hour", h) .. tag("minute", m) .. tag("second", s))
            table.insert(cpp, ("QTime(%d, %d, %d)"):format(h, m, s))
        end
        return tag(typ:sub(2):lower(), table.concat(xml)),
            #cpp == 1 and cpp[1] or "QDateTime(" .. table.concat(cpp, ", ") .. ")"
    end
    error("不支持的属性类型 " .. typ, 0)
end
function M.encode(d, value)
    local ok, xml, cpp = pcall(encode, d, tostring(value))
    if not ok then
        return nil, xml
    end
    return { xml = xml, cpp = cpp }
end

local function decode_xml(d, raw)
    local function get(k, default)
        return raw:match("<" .. k .. ">([^<]*)</" .. k .. ">") or default
    end
    local t = d.type
    local s = raw:match("^%s*<[%w_]+[^>]*>(.-)</[%w_]+>%s*$") or ""
    if t == "QCursor" then
        return "Qt::" .. s
    end
    if t == "QRect" then
        return get("x") .. "," .. get("y") .. " " .. get("width") .. "x" .. get("height")
    elseif t == "QSize" then
        return get("width") .. "x" .. get("height")
    elseif t == "QSizePolicy" then
        return table.concat(
            {
                raw:match('hsizetype="(%w+)"'),
                raw:match('vsizetype="(%w+)"'),
                get("horstretch", "0"),
                get("verstretch", "0"),
            },
            ","
        )
    elseif t == "QFont" then
        return table.concat(
            { unesc(get("family", "")), get("pointsize", ""), get("bold", "false"), get("italic", "false") },
            ","
        )
    elseif t == "QPalette" then
        local values = {}
        for role, r, g, b in
            (raw:match("<active>(.-)</active>") or ""):gmatch(
                '<colorrole role="(%w+)">.-<red>(%d+)</red>.-<green>(%d+)</green>.-<blue>(%d+)</blue>'
            )
        do
            table.insert(values, ("%s=#%02x%02x%02x"):format(role, r, g, b))
        end
        return table.concat(values, ",")
    elseif t == "QLocale" then
        return raw:match('language="(%w+)"') .. "," .. raw:match('country="(%w+)"')
    elseif t == "QDate" or t == "QTime" or t == "QDateTime" then
        local a = {}
        if t ~= "QTime" then
            table.insert(a, ("%04d-%02d-%02d"):format(get("year"), get("month"), get("day")))
        end
        if t ~= "QDate" then
            table.insert(a, ("%02d:%02d:%02d"):format(get("hour"), get("minute"), get("second")))
        end
        return table.concat(a, " ")
    elseif t == "QUrl" then
        return unesc(get("string", ""))
    elseif t == "QStringList" then
        local items = {}
        for item in raw:gmatch("<string%f[^%w][^>]*>(.-)</string>") do
            table.insert(items, unesc(item))
        end
        return vim.json.encode(items)
    elseif t == "QIcon" then
        return unesc(get("normaloff", s))
    end
    return unesc(s)
end
function M.read_xml(d, raw)
    local ok, value = pcall(decode_xml, d, raw)
    if ok then
        return value
    end
end
local escapes = { n = "\n", t = "\t", r = "\r", ['"'] = '"', ["\\"] = "\\" }
local function unquote(s)
    if not s then
        return
    end
    local valid = true
    local out = s:gsub("\\(.)", function(c)
        if not escapes[c] then
            valid = false
        end
        return escapes[c]
    end)
    if valid and quote(out) == '"' .. s .. '"' then
        return out
    end
end
local function string_literal(v)
    local raw = v:match('^"(.*)"$')
    for _, f in ipairs({ "tr", "QStringLiteral", "QString::fromUtf8", "QString" }) do
        raw = raw or v:match("^" .. f .. '%(%s*"(.*)"%s*%)$')
    end
    return unquote(raw)
end
-- Accept only literal arguments. Never treat the first string embedded in
-- an arbitrary expression as an editable value.
function M.read_cpp(d, raw)
    local v = vim.trim(raw)
    local t = d.type
    if t == "QString" then
        return string_literal(v)
    end
    local compact = v:gsub("%s+", "")
    if t == "QSize" or t == "QRect" or t == "QMargins" then
        v = compact:match("^" .. t .. "%((.-)%)$") or compact
        if t == "QSize" then
            v = v:gsub(",", "x")
        end
        if t == "QRect" then
            v = v:gsub("^(%-?%d+,%-?%d+),(%d+),(%d+)$", "%1 %2x%3")
        end
    elseif t == "QPixmap" or t == "QIcon" or t == "QUrl" or t == "QKeySequence" or t == "QTimeZone" then
        return string_literal(v:match("^" .. t .. "%((.*)%)$") or v)
    elseif t == "QFont" then
        local family, size, weight, italic =
            v:match('^QFont%(QStringLiteral%("(.-)"%),%s*(%d+),%s*QFont::(%w+),%s*(%w+)%)$')
        if not family or (weight ~= "Bold" and weight ~= "Normal") then
            return
        end
        v = table.concat({ unquote(family) or "", size, tostring(weight == "Bold"), italic }, ",")
    elseif t == "QSizePolicy" then
        local h, y = compact:match("QSizePolicy::(%w+),QSizePolicy::(%w+)")
        if not h then
            return
        end
        v = h
            .. ","
            .. y
            .. ","
            .. (compact:match("HorizontalStretch%((%d+)%)") or "0")
            .. ","
            .. (compact:match("VerticalStretch%((%d+)%)") or "0")
    elseif t == "QPalette" then
        local a = {}
        for role, color in v:gmatch('QPalette::(%w+), QColor%("#(%x+)"%)') do
            table.insert(a, role .. "=#" .. color)
        end
        v = table.concat(a, ",")
    elseif t == "QStringList" then
        local a = {}
        for s in v:gmatch('tr%("(.-)"%)') do
            table.insert(a, unquote(s))
        end
        v = vim.json.encode(a)
    elseif t == "QLocale" then
        v = compact:match("^QLocale%(QLocale::(%w+,QLocale::%w+)%)$") or ""
        v = v:gsub("QLocale::", "")
    elseif t == "QDate" or t == "QTime" or t == "QDateTime" then
        local a = {}
        local y, m, day = compact:match("QDate%((%d+),(%d+),(%d+)%)")
        local h, minute, s = compact:match("QTime%((%d+),(%d+),(%d+)%)")
        if y then
            table.insert(a, ("%04d-%02d-%02d"):format(y, m, day))
        end
        if h then
            table.insert(a, ("%02d:%02d:%02d"):format(h, minute, s))
        end
        v = table.concat(a, " ")
    elseif t == "QCursor" then
        v = v:match("^QCursor%((.*)%)$") or v
    end
    local e = M.encode(d, v)
    if not e then
        return
    end
    if t == "QSize" or t == "QMargins" or t == "QRect" or t == "int" or t == "double" or t == "bool" or d.enum then
        return v
    end
    if
        e.cpp:gsub("%s+", "") == compact
        or (t == "QSizePolicy" and "QSizePolicy(" .. compact .. ")" == e.cpp:gsub("%s+", ""))
    then
        return v
    end
end

M.margin_keys = { "leftMargin", "topMargin", "rightMargin", "bottomMargin" }
function M.xml(d, v)
    local encoded, err = M.encode(d, v)
    if not encoded then
        return nil, err
    end
    if d.type == "QMargins" then
        local a = split(encoded.cpp)
        local out = {}
        for i, key in ipairs(M.margin_keys) do
            out[key] = tag("number", a[i])
        end
        return out
    end
    if not encoded.xml then
        return nil, "该类型仅支持 C++"
    end
    return { [d.name] = encoded.xml }
end
function M.property(key, inner)
    local attr = special[key] and ' stdset="0"' or ""
    return ('<property name="%s"%s>%s</property>'):format(key, attr, inner)
end
local tags =
    { items = "item", horizontalHeaderLabels = "column", verticalHeaderLabels = "row", headerLabels = "column" }
function M.list_xml(key, value)
    local blocks = {}
    for _, text in ipairs(vim.json.decode(value)) do
        table.insert(blocks, tag(tags[key], M.property("text", tag("string", esc(text)))))
    end
    return blocks
end
-- Some Qt widget headers only forward-declare these types. A preview must
-- show the includes too, both for insertion and subsequent property changes.
function M.includes(source, kind, values, widget)
    local present, needed = {}, {}
    for s in source:gmatch("[^\n]+") do
        local h = s:match('^%s*#%s*include%s*[<"]([^>"]+)')
        if h then
            present[h:match("[^/]+$")] = true
        end
    end
    if present.QtWidgets then
        return {}
    end
    if widget then
        needed[kind] = true
    end
    local defs = M.schema(kind)
    for k, v in pairs(values or {}) do
        local t = defs[k].type
        if v and t:match("^Q%w+$") and t ~= "QString" and t ~= "QMargins" then
            needed[t] = true
        end
    end
    local out = {}
    for _, t in ipairs(M.sorted(needed)) do
        if not present[t] then
            table.insert(out, "#include <" .. t .. ">")
        end
    end
    return out
end
function M.generate(kind, values, expr)
    local out, tail = {}, {}
    local defs = M.schema(kind)
    for _, k in ipairs(M.sorted(values or {})) do
        local d = defs[k]
        if not d then
            return nil, "未知属性 " .. k
        end
        local e, err = M.encode(d, values[k])
        if not e then
            return nil, err
        end
        if expr then
            table.insert(out, expr .. "->" .. d.setter .. "(" .. e.cpp .. ");")
        elseif d.list then
            vim.list_extend(tail, M.list_xml(k, values[k]))
        else
            local props, msg = M.xml(d, values[k])
            if not props then
                return nil, msg
            end
            for _, name in ipairs(M.sorted(props)) do
                table.insert(out, M.property(name, props[name]))
            end
        end
    end
    return vim.list_extend(out, tail)
end
return M
