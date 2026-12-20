-- A model is tied to one source snapshot. The editor stages changes and
-- commits a single buffer edit only after checking that snapshot.
local P = require("qt-assistant.core.widget_properties")
local M = {}
local function raw_value(xml, r)
    return xml:sub(r.first, r.last):match("^<property[^>]*>%s*(.-)%s*</property>$")
end
local function patch(text, edits)
    table.sort(edits, function(a, b)
        -- An insertion can share the start of a compact inline property.
        if a[1] == b[1] then
            return a[2] > b[2]
        end
        return a[1] > b[1]
    end)
    for _, e in ipairs(edits) do
        text = text:sub(1, e[1] - 1) .. e[3] .. text:sub(e[2] + 1)
    end
    return text
end
local function replace_value(original, encoded)
    local name, attr = original:match("^<([%w_]+)([^>]*)>")
    local tag, body = encoded:match("^<([%w_]+)>(.*)</[%w_]+>$")
    if (name == "string" or name == "cstring") and tag == "string" then
        return "<" .. name .. attr:gsub("/%s*$", "") .. ">" .. body .. "</" .. name .. ">"
    end
    return encoded
end
local function write_ui(m, changes)
    local n, xml = m.node, m.source
    local edits, props, items = {}, {}, {}
    local function change(key, encoded)
        local r = n.prop_ranges[key]
        if r then
            local original = xml:sub(r.first, r.last)
            local old = raw_value(xml, r)
            local value = ""
            if encoded then
                local a, b = original:find(old, 1, true)
                value = original:sub(1, a - 1) .. replace_value(old, encoded) .. original:sub(b + 1)
            end
            table.insert(edits, { r.first, r.last, value })
        elseif encoded then
            table.insert(props, P.property(key, encoded))
        end
    end
    for _, key in ipairs(P.sorted(changes)) do
        local d, v = m.defs[key], changes[key]
        if d.list then
            local blocks = v and P.list_xml(key, v) or {}
            local old = n.lists and n.lists[key] or {}
            if #old > 0 then
                for i, r in ipairs(old) do
                    table.insert(edits, { r.first, r.last, i == 1 and table.concat(blocks, "\n") or "" })
                end
            else
                vim.list_extend(items, blocks)
            end
        elseif v == false then
            for _, k in ipairs(d.type == "QMargins" and P.margin_keys or { key }) do
                change(k)
            end
        else
            local values, err = P.xml(d, v)
            if not values then
                return nil, err
            end
            for _, k in ipairs(P.sorted(values)) do
                change(k, values[k])
            end
        end
    end
    local indent = m.lines[n.start_line]:match("^%s*")
    local function block(parts)
        return #parts > 0 and "\n" .. indent .. " " .. table.concat(parts, "\n" .. indent .. " ") or ""
    end
    if n.self_closing and (#props + #items > 0) then
        local start = xml:sub(1, n.open_end):find("/%s*>$")
        table.insert(
            edits,
            { start, n.open_end, ">" .. block(props) .. block(items) .. "\n" .. indent .. "</" .. n.element .. ">" }
        )
    else
        if #props > 0 then
            table.insert(edits, { n.open_end + 1, n.open_end, block(props) })
        end
        if #items > 0 then
            local pos = 1 + n.close_col
            for i = 1, n.end_line - 1 do
                pos = pos + #m.lines[i] + 1
            end
            if pos == n.open_end + 1 and #props > 0 then
                edits[#edits][3] = block(props) .. block(items)
            else
                table.insert(edits, { pos, pos - 1, block(items) .. "\n" .. indent })
            end
        end
    end
    return patch(xml, edits)
end
function M.ui(xml, n)
    local m = {
        mode = "ui",
        source = xml,
        node = n,
        defs = P.schema(n.kind),
        lines = vim.split(xml, "\n", { plain = true }),
        values = {},
        locked = {},
        write = write_ui,
    }
    -- Keep explicitly declared properties on promoted/custom widgets even
    -- when their class isn't in the shipped Qt meta-object catalog.
    local tags = {
        string = "QString",
        cstring = "QString",
        number = "int",
        double = "double",
        bool = "bool",
        size = "QSize",
        rect = "QRect",
        font = "QFont",
        pixmap = "QPixmap",
        iconset = "QIcon",
    }
    local known = vim.tbl_extend("force", {}, m.defs)
    for key, r in pairs(n.prop_ranges) do
        if not known[key] and not (known.contentsMargins and vim.tbl_contains(P.margin_keys, key)) then
            local t = tags[raw_value(xml, r):match("^<(%w+)")]
            known[key] = { name = key, group = "已有属性", type = t or "XML" }
            if not t then
                m.locked[key] = "未识别的 XML 属性类型"
            end
        end
    end
    m.defs = known
    if known.timeZone then
        m.locked.timeZone = "QTimeZone 仅支持 C++"
    end
    for key, d in pairs(m.defs) do
        local r = n.prop_ranges[key]
        if d.type == "QMargins" then
            local values, found = {}, false
            for i, k in ipairs(P.margin_keys) do
                local range = n.prop_ranges[k]
                if range then
                    found = true
                end
                values[i] = range and raw_value(xml, range):match("<number>(.-)</number>") or "-1"
            end
            if found then
                m.values[key] = table.concat(values, ",")
            end
        elseif d.list and n.lists and n.lists[key] then
            local values = {}
            for _, part in ipairs(n.lists[key]) do
                local body = xml:sub(part.first, part.last)
                local text =
                    body:match('^<%w+>%s*<property name="text">%s*(<string>.-</string>)%s*</property>%s*</%w+>$')
                if not text or text:find("</string>.-<string>") or text:find("<property") then
                    m.locked[key] = "含图标或自定义项，请在源文件中编辑"
                    break
                end
                table.insert(values, P.read_xml({ type = "QString" }, text))
            end
            m.values[key] = vim.json.encode(values)
        elseif r then
            local raw = raw_value(xml, r)
            local value = P.read_xml(d, raw)
            m.values[key] = value or n.props[key]
            if not value then
                m.locked[key] = "无法无损转换该值"
            end
            if d.type == "QPalette" or d.type == "QFont" or d.type == "QIcon" or d.type == "QPixmap" then
                local e = value and P.encode(d, value)
                if not e or raw:gsub(">%s+<", "><") ~= e.xml then
                    m.complex = m.complex or {}
                    m.complex[key] = true
                end
            end
        end
    end
    return m
end
local function write_cpp(m, changes)
    local lines = vim.list_slice(m.lines, 1)
    local add = {}
    local after = m.anchor
    local dependencies = {
        horizontalHeaderLabels = "columnCount",
        verticalHeaderLabels = "rowCount",
        headerLabels = "columnCount",
        currentIndex = "items",
        currentRow = "items",
        checked = "checkable",
        currentText = "editable",
    }
    for _, k in ipairs(P.sorted(changes)) do
        local d, v = m.defs[k], changes[k]
        local row = m.rows[k]
        if v == false then
            if row then
                lines[row] = m.suffix[k]:match("%S") and m.indent[k] .. vim.trim(m.suffix[k]) or false
            end
        else
            local code = P.generate(m.node.kind, { [k] = v }, m.node.cpp_expr)[1]
            if row then
                -- Keep the original translation policy of direct string setters.
                if d.type == "QString" and not lines[row]:find("%(%s*tr%s*%(") then
                    code = code:gsub("%(tr%(", "(QStringLiteral(", 1)
                end
                lines[row] = m.indent[k] .. code .. m.suffix[k]
            else
                local prior = dependencies[k]
                if prior and m.rows[prior] and changes[prior] ~= false then
                    after = math.max(after, m.rows[prior])
                end
                if k == "value" then
                    for _, limit in ipairs({ "minimum", "maximum" }) do
                        if m.rows[limit] and changes[limit] ~= false then
                            after = math.max(after, m.rows[limit])
                        end
                    end
                end
                table.insert(add, code)
            end
        end
    end
    if #add > 0 then
        local anchor = lines[after]
        if
            not anchor
            or not (anchor:match(";%s*$") or anchor:match(";%s*//"))
            or anchor:match("[{}]")
            or anchor:match(";.-;")
        then
            return nil, "请把构造或 setupUi 语句放在单独一行"
        end
        local indent = anchor:match("^%s*")
        lines[after] = anchor .. "\n" .. indent .. table.concat(add, "\n" .. indent)
    end
    local headers = P.includes(m.source, m.node.kind, changes)
    vim.list_extend(headers, lines)
    return table.concat(
        vim.tbl_filter(function(s)
            return s ~= false
        end, headers),
        "\n"
    )
end
function M.cpp(source, n)
    local m = {
        mode = "cpp",
        source = source,
        node = n,
        defs = P.schema(n.kind),
        lines = vim.split(source, "\n", { plain = true }),
        values = {},
        locked = {},
        rows = {},
        indent = {},
        suffix = {},
        anchor = n.setup_line or n.start_line,
        write = write_cpp,
    }
    local expr = vim.pesc(n.cpp_expr)
    local line = m.lines[m.anchor] or ""
    local rootindent = line:match("^%s*")
    local stop = #m.lines + 1
    for i = m.anchor + 1, #m.lines do
        local indent = m.lines[i]:match("^(%s*)}")
        if indent and #indent <= #rootindent then
            stop = i
            break
        end
    end
    for k, d in pairs(m.defs) do
        local row = n.prop_lines and n.prop_lines[k]
        local pattern = "^(%s*)" .. expr .. "%s*%->%s*" .. d.setter .. "%s*%((.*)%)%s*;(.*)$"
        -- Initializers containing braces (QStringList or lambdas) are not split
        -- into statements by the layout parser. Recognize our own standalone calls.
        if d.list or d.type == "QPalette" or d.type == "QSizePolicy" or d.type == "QStringList" then
            for i = m.anchor + 1, stop - 1 do
                if m.lines[i]:match(pattern) then
                    if row and row ~= i then
                        m.locked[k] = "存在多次赋值"
                    end
                    row = i
                end
            end
        end
        if row then
            local indent, arg, suffix = m.lines[row]:match(pattern)
            local val = arg and P.read_cpp(d, arg)
            m.values[k] = val or n.props[k] or arg or "表达式"
            if
                not val
                or row <= m.anchor
                or row >= stop
                or indent ~= rootindent
                or not (suffix:match("^%s*$") or suffix:match("^%s*//"))
                or (n.repeated and n.repeated[k])
            then
                m.locked[k] = "动态、跨行或重复赋值，请在源文件编辑"
            else
                m.rows[k], m.indent[k], m.suffix[k] = row, indent, suffix
            end
        elseif n.element == "cpp" and n.props[k] then
            m.values[k] = n.props[k]
            m.constructor = m.constructor or {}
            m.constructor[k] = true
        end
    end
    return m
end
function M.plan(m, changes)
    for k, v in pairs(changes) do
        if not m.defs[k] then
            return nil, "未知属性 " .. k
        end
        if m.locked[k] then
            return nil, m.locked[k]
        end
        if v ~= false then
            local e, msg = P.encode(m.defs[k], v)
            if not e then
                return nil, msg
            end
        end
    end
    local function get(k)
        if changes[k] ~= nil then
            return changes[k]
        end
        return m.values[k]
    end
    if changes.minimum or changes.maximum or changes.value then
        local lo, hi, v = tonumber(get("minimum")), tonumber(get("maximum")), tonumber(get("value"))
        if lo and hi and lo > hi then
            return nil, "最小值不能大于最大值"
        end
        if changes.value and v and (lo and v < lo or hi and v > hi) then
            return nil, "当前值不在设定范围内"
        end
    end
    changes = vim.tbl_extend("force", {}, changes)
    for key, count in pairs({
        horizontalHeaderLabels = "columnCount",
        verticalHeaderLabels = "rowCount",
        headerLabels = "columnCount",
    }) do
        local size, labels = tonumber(get(count)), get(key)
        if (changes[key] or changes[count]) and labels and size and not m.locked[key] then
            if #vim.json.decode(labels) > size then
                return nil, key .. " 超过 " .. count .. "，请先增加行列数"
            end
        elseif changes[key] and not size and m.draft then
            changes[count] = tostring(#vim.json.decode(labels))
        elseif changes[key] and not size and m.mode == "cpp" and key ~= "headerLabels" then
            return nil, "请先在 C++ 中设定 " .. count .. "，以免覆盖已有表格数据"
        end
    end
    if changes.minimumSize or changes.maximumSize then
        local function size(key)
            local s = get(key)
            if s then
                local e = P.encode(m.defs[key], s)
                if e then
                    return e.cpp:match("QSize%((%d+), (%d+)%)")
                end
            end
        end
        local x, y = size("minimumSize")
        local w, h = size("maximumSize")
        if x and w and (tonumber(x) > tonumber(w) or tonumber(y) > tonumber(h)) then
            return nil, "最小尺寸不能超过最大尺寸"
        end
    end
    return m:write(changes)
end

function M.targets(ctx, node)
    local targets = {}
    if node.element ~= "cpp" and node.prop_ranges and node.end_line and node.close_col then
        targets.ui = M.ui(ctx.xml, node)
    end
    if node.cpp_expr then
        targets.cpp = M.cpp(ctx.source, node)
    end
    return targets
end
function M.apply(path, source, updated)
    local api = vim.api
    local b = vim.fn.bufadd(path)
    vim.fn.bufload(b)
    if not vim.bo[b].modifiable or vim.bo[b].readonly then
        return nil, "文件只读"
    end
    local old = api.nvim_buf_get_lines(b, 0, -1, false)
    if table.concat(old, "\n") ~= source then
        return nil, "源文件已改动，请重新打开属性编辑器"
    end
    if source == updated then
        return true
    end
    local new = vim.split(updated, "\n", { plain = true })
    local first, last = 0, 0
    while old[1 + first] and old[1 + first] == new[1 + first] do
        first = first + 1
    end
    while last < math.min(#old, #new) - first and old[#old - last] == new[#new - last] do
        last = last + 1
    end
    vim.bo[b].buflisted = true
    api.nvim_buf_set_lines(b, first, #old - last, false, vim.list_slice(new, first + 1, #new - last))
    return true
end
return M
