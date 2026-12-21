-- Static form model shared by the insert panel and the widget manager.
-- Positions are Qt's zero-based item coordinates, never guessed pixel sizes.
local M = {}
local function attr(attrs, name)
    return attrs:match("%f[%w]" .. name .. "%s*=%s*[\"'](.-)[\"']")
end

local function value(text)
    local function part(tag)
        return text:match("<" .. tag .. ">([%-0-9]+)</" .. tag .. ">")
    end
    local w, h, x, y = part("width"), part("height"), part("x"), part("y")
    if w and h then
        return (x and y and x .. "," .. y .. " " or "") .. w .. "x" .. h
    end
    local out = vim.trim(text:gsub("<[^>]*>", ""))
    return (out:gsub("&lt;", "<"):gsub("&gt;", ">"):gsub("&quot;", '"'):gsub("&apos;", "'"):gsub("&amp;", "&"))
end

local function add(tree, node)
    node.props = node.props or {}
    node.rowspan, node.colspan = node.rowspan or 1, node.colspan or 1
    node.container = not node.spacer
    tree[#tree + 1] = node
    return node
end

function M.path(node)
    local parts, seen = {}, {}
    while node and not seen[node] do
        seen[node] = true
        table.insert(parts, 1, node.name or node.kind)
        node = node.parent
    end
    return table.concat(parts, " └ "), #parts - 1
end

function M.ui(xml, include_actions)
    local text = (xml or ""):gsub("<!%-%-.-%-%->", function(s)
        return (s:gsub("[^\n]", " "))
    end)
    local tree, stack, item = {}, {}, nil
    local actions = {}
    local pos, line, counted, last_nl = 1, 1, 1, 0
    local function location(offset)
        local part = text:sub(counted, offset - 1)
        local _, n = part:gsub("\n", "")
        if n > 0 then
            last_nl = counted + part:match(".*()\n") - 1
        end
        line = line + n
        counted = offset
        return line, offset - last_nl - 1
    end
    while true do
        local at, stop, slash, tag, attrs = text:find("<(/?)([%w_]+)([^>]*)>", pos)
        if not at then
            break
        end
        pos = stop + 1
        local closed = attrs:match("/%s*$")
        local current = stack[#stack]
        if tag == "action" and slash == "" and not closed then
            -- QAction definitions often follow the toolbar and belong to the
            -- main window. Do not leak their text into the window properties.
            local a, b = text:find("</action>", pos, true)
            if a then
                local name = attr(attrs, "name")
                local props = {}
                for attributes, inner in xml:sub(pos, a - 1):gmatch("<property([^>]*)>(.-)</property>") do
                    local key = attr(attributes, "name")
                    if key then
                        props[key] = value(inner)
                    end
                end
                if name then
                    actions[name] = props
                end
                pos = b + 1
            end
        elseif tag == "addaction" and include_actions and current and current.kind == "QToolBar" and slash == "" then
            local line_no = location(at)
            local action = add(
                tree,
                {
                    kind = "QAction",
                    name = attr(attrs, "name"),
                    parent = current,
                    element = "action",
                    start_line = line_no,
                    end_line = line_no,
                }
            )
            action.path, action.depth = M.path(action)
        elseif (tag == "item" or tag == "column" or tag == "row") and current
            and (current.kind == "QComboBox" or current.kind == "QListWidget" or current.kind == "QTableWidget"
                or current.kind == "QTreeWidget") and slash == "" then
            local key = tag == "column" and (current.kind == "QTreeWidget" and "headerLabels" or "horizontalHeaderLabels")
                or tag == "row" and "verticalHeaderLabels" or "items"
            local a,b = pos,stop
            if not closed then a,b = text:find("</"..tag..">", pos, true) end
            if b then
                current.lists = current.lists or {}
                local list = current.lists[key] or {}
                list[#list+1] = {first=at,last=b}
                current.lists[key] = list
                pos = b+1
            end
        elseif tag == "item" then
            if slash == "" and not closed then
                item = {
                    row = tonumber(attr(attrs, "row")),
                    column = tonumber(attr(attrs, "column")),
                    rowspan = tonumber(attr(attrs, "rowspan")),
                    colspan = tonumber(attr(attrs, "colspan")),
                }
            else
                item = nil
            end
        elseif tag == "property" and current and slash == "" and not closed then
            local key = attr(attrs, "name")
            local a, b = text:find("</property>", pos, true)
            if key and a then
                if not item then
                    current.props[key] = value(xml:sub(pos, a - 1))
                    current.prop_ranges[key] = { first = at, last = b }
                end
                pos = b + 1
            end
        elseif tag == "widget" or tag == "layout" or tag == "spacer" then
            if slash == "" then
                local node = add(tree, item or {})
                item = nil
                node.start_line = location(at)
                node.open_end, node.prop_ranges = stop, {}
                node.kind = tag == "spacer" and "QSpacerItem" or attr(attrs, "class") or tag
                node.name, node.parent = attr(attrs, "name"), current
                node.spacer = tag == "spacer"
                node.element = node.spacer and "widget" or tag
                node.container = not node.spacer
                node.path, node.depth = M.path(node)
                if closed then
                    node.end_line, node.close_col = location(stop - #closed)
                    node.self_closing = true
                else
                    stack[#stack + 1] = node
                end
            elseif current then
                current.end_line, current.close_col = location(at)
                table.remove(stack)
            end
        end
    end
    for _, node in ipairs(stack) do
        node.end_line = node.start_line
    end
    for _, node in ipairs(tree) do
        if node.element == "action" then
            node.props = vim.tbl_extend("force", {}, actions[node.name] or {})
        end
    end
    return tree
end

-- Mask comments and strings before splitting statements so quoted examples
-- and semicolons in text never become controls or layout operations.
local analysis = require("qt-assistant.core.widget_analysis")
local function mask(source)
    local literals, output, pos = {}, {}, 1
    while pos <= #source do
        local at = source:find("[\"'/]", pos)
        if not at then
            output[#output + 1] = source:sub(pos)
            break
        end
        output[#output + 1] = source:sub(pos, at - 1)
        local c, pair = source:sub(at, at), source:sub(at, at + 1)
        local last, replacement = at, " "
        if pair == "//" then
            last = (source:find("\n", at, true) or #source + 1) - 1
        elseif pair == "/*" then
            last = (source:find("*/", at + 2, true) or #source - 1) + 1
        elseif c == "/" then
            replacement = c
        else
            last = at + 1
            while last <= #source and source:sub(last, last) ~= c do
                last = last + (source:sub(last, last) == "\\" and 2 or 1)
            end
            literals[#literals + 1] = source:sub(at + 1, last - 1)
            replacement = "@" .. #literals .. "@"
        end
        local _, n = source:sub(at, last):gsub("\n", "")
        output[#output + 1] = replacement .. string.rep("\n", n)
        pos = last + 1
    end
    return table.concat(output), literals
end

local function statements(ctx, emit)
    local masked, literals = mask(ctx.source)
    local db = analysis.project(ctx, masked, literals, mask)
    local annotate = analysis.loops(masked, literals)
    local line = 1
    for stmt, sep, pos in masked:gmatch("([^;{}]*)([;{}])()") do
        local _, n = stmt:gsub("\n", "")
        line = line + n
        if sep == ";" then
            emit(vim.trim(stmt:gsub("%s+", " ")), line, literals, db, annotate, pos - 1)
        end
    end
end

local function parse_cpp(tree, ctx)
    local names, setup, prefix = {}, nil, nil
    local indexed = {}
    local sequence = 0
    for _, n in ipairs(tree) do
        if n.row and n.parent then
            n.parent.next_row = math.max(n.parent.next_row or 0, n.row + n.rowspan)
        end
    end
    local function find(expr)
        expr = expr:gsub("^this%s*%->%s*", ""):gsub("%s+", "")
        return names[expr]
    end
    local function main_window(ln)
        if not names.this then
            names.this = add(
                tree,
                {
                    kind = "QMainWindow",
                    name = "this",
                    cpp_expr = "this",
                    element = "cpp",
                    start_line = ln,
                    end_line = ln,
                    insert_line = ln,
                }
            )
        end
        return names.this
    end
    local function place(parent, child, row, col, rs, cs)
        if not child or child == parent then
            return
        end
        sequence = sequence + 1
        child.parent, child.placement = parent, sequence
        child.insert_index, child.dynamic_index = nil, nil
        child.row, child.column = tonumber(row), tonumber(col)
        if child.dimensions then child.row_expr, child.col_expr = row, col end
        child.rowspan, child.colspan = tonumber(rs) or 1, tonumber(cs) or 1
        child.dynamic = M.grid(parent) and (not child.row or not child.column)
        if child.row then
            parent.next_row = math.max(parent.next_row or 0, child.row + child.rowspan)
        end
    end
    statements(ctx, function(stmt, ln, strings, db, annotate, pos)
        stmt = stmt:gsub("%s*%->%s*", "->"):gsub("%s*%.%s*", ".")
        local function literal(s)
            local num = s:match("@(%d+)@")
            return num and strings[tonumber(num)] or s
        end
        local ui = stmt:match("([%w_]+%s*[%->%.]+)%s*setupUi%s*%(%s*this%s*%)")
        if ui then
            prefix, setup = ui:gsub("%s+", ""), ln
            for _, n in ipairs(tree) do
                if not n.parent and n.element == "widget" then
                    n.cpp_expr, n.insert_line, n.setup_line = "this", setup, setup
                    names.this = n
                elseif n.element ~= "cpp" and n.name and n.parent and not n.spacer then
                    n.cpp_expr, n.insert_line, n.setup_line = prefix .. n.name, setup, setup
                    names[n.cpp_expr] = n
                end
            end
        end
        local name, kind, args = stmt:match("([%w_]+)%s*=%s*new%s+([%w_:]+)%s*(.*)$")
        local fact, call
        if not name then
            name, call, args = stmt:match("([%w_]+)%s*=%s*([%w_:%.%->]+)%s*(%b())$")
            fact = call and analysis.factory(db, call)
            kind = fact and fact.kind
        end
        kind = kind and kind:match("([%w_]+)$")
        local base = analysis.base(db, kind)
        if name and base then
            local node = add(tree, {
                element = "cpp",
                kind = kind,
                base_kind = base,
                paint = db.painters[kind],
                project_root = db.painters[kind] and db.root,
                initial_dark = db.painters[kind] and (args:match("^%(%s*true%f[^%w_]") and "true" or "false"),
                factory = fact and call,
                origin = fact and fact.path,
                origin_line = fact and fact.line,
                name = name,
                cpp_expr = name,
                start_line = ln,
                end_line = ln,
                insert_line = ln,
            })
            names[name] = node
            local params = args:match("^%((.*)%)$") or ""
            node.parent = find(params:match("([^,]+)$") or "")
            local parts = vim.split(params, "%s*,%s*")
            local arg = fact and (parts[fact.slot] or "") or parts[1] or ""
            local text = fact and fact.text
            if not text and arg:match("^%s*[%w_:]*%s*%(?%s*@%d+@") then text = literal(arg) end
            if text then
                node.initial_text = text
                node.props[base == "QGroupBox" and "title" or "text"] = text
            end
            annotate(pos, node, arg)
            if base == "QLabel" and not text and not node.labels and params:find(",") then
                node.dynamic_text = true
                if arg ~= "" then node.bindings = { text = arg } end
            end
            return
        end
        -- Indexed aliases share a declaration. Never edit one instance as a separate setter.
        local array, item = stmt:match("^([%w_]+)%s*%[%s*[%w_]+%s*%]%s*=%s*([%w_]+)$")
        if array and names[item] then
            indexed[array] = names[item]
            return
        end
        local receiver, offset, setter, value = stmt:match("^([%w_]+)%s*%[([%w_]+)%]%->set(%u[%w_]*)%s*%((.*)%)$")
        if receiver and indexed[receiver] then
            local target = indexed[receiver]
            local key = setter:sub(1,1):lower() .. setter:sub(2)
            target.indexed_props = target.indexed_props or {}
            local slot = tonumber(offset) or "*"
            local overrides = target.indexed_props[slot] or {}
            target.indexed_props[slot] = overrides
            local plain = value:match("^@%d+@$") or value:match("^QStringLiteral%(@%d+@%)$")
            local decoded = value:gsub("@(%d+)@", function(id)
                return string.format("%q", strings[tonumber(id)])
            end)
            overrides[key] = {
                value = plain and literal(value) or decoded,
                line = ln, variable = slot == "*" and offset or nil,
                dynamic = not plain and not tonumber(value) and value ~= "true" and value ~= "false",
            }
            if key == "text" then target.dynamic_text = true end
            return
        end
        local alias, ref = stmt:match("^([%w_]+)%s*=%s*([%w_]+)$")
        if alias and names[ref] and not names[alias] then
            names[alias] = names[ref]
            names[ref].alias = names[ref].alias or alias
            return
        end
        local bar, title = stmt:match("([%w_]+)%s*=%s*addToolBar%s*%((.*)%)$")
        if not bar then
            bar, title = stmt:match("([%w_]+)%s*=%s*this%->addToolBar%s*%((.*)%)$")
        end
        if bar and title:find("@%d+@") then
            local main = main_window(ln)
            local toolbar = add(
                tree,
                {
                    kind = "QToolBar",
                    name = bar,
                    cpp_expr = bar,
                    element = "cpp",
                    start_line = ln,
                    end_line = ln,
                    insert_line = ln,
                    props = { windowTitle = literal(title) },
                }
            )
            names[bar] = toolbar
            place(main, toolbar)
            main.insert_line = ln
            return
        end
        local expr, method, params = stmt:match("([%w_%.%->]+)%->([%w_]+)%s*%((.*)%)$")
        if not expr then
            method, params = stmt:match("^([%w_]+)%s*%((.*)%)$")
            if method ~= "setCentralWidget" and method ~= "addToolBar" then
                return
            end
            expr = "this"
        end
        local parent = find(expr)
        if expr == "this" and (method == "setCentralWidget" or method == "addToolBar") then
            parent = main_window(ln)
        end
        if not parent then
            return
        end
        local args2 = vim.split(vim.trim(params), "%s*,%s*")
        local a, b, c, d, e = unpack(args2)
        if method == "setCentralWidget" and parent.kind == "QMainWindow" then
            local center = find(a)
            if center then
                center.central = true
                place(parent, center)
                parent.insert_line = ln
            end
        elseif method == "addToolBar" and parent.kind == "QMainWindow" then
            place(parent, find(b or a))
            parent.insert_line = ln
        elseif method == "addAction" and parent.kind == "QToolBar" then
            place(parent, find(a))
            parent.insert_line = ln
        elseif method == "insertWidget" or method == "insertLayout" then
            -- Ignore commas inside index expressions such as qMax(0, count() - 1).
            local flat = params:gsub("%b()", "()")
            local pos, target = flat:match("^%s*([^,]+),%s*([^,]+)")
            local child = target and find(target)
            if child and child ~= parent then
                place(parent, child)
                child.insert_index = tonumber(pos)
                child.dynamic_index = not child.insert_index
            end
        elseif method == "addWidget" or method == "addLayout" then
            parent.insert_line = ln
            if parent.kind == "QGridLayout" then
                place(parent, find(a), b, c, d, e)
            else
                place(parent, find(a))
            end
        elseif method == "addRow" then
            local row = parent.next_row or 0
            parent.next_row, parent.insert_line = row + 1, ln
            local label = find(a)
            if b and a:find("@%d+@") then
                label = add(
                    tree,
                    { element = "cpp", kind = "QLabel", props = { text = literal(a) }, start_line = ln, end_line = ln }
                )
            end
            place(parent, label, row, 0, 1, b and 1 or 2)
            if b then
                place(parent, find(b), row, 1)
            end
        elseif (method == "setWidget" or method == "setLayout") and parent.kind == "QFormLayout" and c then
            place(parent, find(c), a, b:match("FieldRole") and 1 or 0, 1, b:match("SpanningRole") and 2 or 1)
            parent.insert_line = ln
        elseif method == "setLayout" or method == "setWidget" then
            place(parent, find(a))
            parent.insert_line = ln
        elseif method:match("^set%u") or method == "addItems" then
            local key = method:sub(4, 4):lower() .. method:sub(5)
            if method == "setWrapping" and (parent.kind == "QListWidget" or parent.kind == "QListView") then key = "isWrapping" end
            if method == "setDropIndicatorShown" then key = "showDropIndicator" end
            if method == "setGroupSeparatorShown" then key = "showGroupSeparator" end
            local v = literal(params)
            if b and (key == "fixedSize" or key == "minimumSize" or key == "maximumSize") then
                v = a .. "x" .. b
            elseif key == "geometry" and d then
                v = a .. "," .. b .. " " .. c .. "x" .. d
            end
            if key == "text" then
                parent.dynamic_text = not params:find("@%d+@")
                if parent.repetitions then annotate(pos, parent, params) end
            end
            if params:match("^[%a_][%w_%.%[%]%->]*$") and params ~= "true" and params ~= "false" then
                parent.bindings = parent.bindings or {}
                parent.bindings[key] = params
            elseif parent.bindings then
                parent.bindings[key] = nil
            end
            if parent.dimensions then
                parent.loop_props = parent.loop_props or {}
                parent.loop_props[key] = params
            end
            parent.props[key] = v
            parent.prop_lines = parent.prop_lines or {}
            if parent.prop_lines[key] then
                parent.repeated = parent.repeated or {}
                parent.repeated[key] = true
            end
            parent.prop_lines[key] = ln
        end
    end)
    for _, n in ipairs(tree) do
        n.path, n.depth = M.path(n)
    end
end

function M.scan(ctx)
    local tree = M.ui(ctx.xml, true)
    if not ctx.source or ctx.source == "" then
        return tree
    end
    parse_cpp(tree, ctx)
    -- C++ declaration order can differ from the final addWidget order.
    local children, ordered, visited = {}, {}, {}
    for i, n in ipairs(tree) do
        local parent = n.parent or tree
        children[parent] = children[parent] or {}
        n.order = n.placement and #tree + n.placement or i
        table.insert(children[parent], n)
    end
    local function walk(n)
        if visited[n] then
            return
        end
        visited[n] = true
        if n ~= tree then
            ordered[#ordered + 1] = n
        end
        if children[n] then
            table.sort(children[n], function(a, b)
                return a.order < b.order
            end)
            local ordered_children = {}
            for _, child in ipairs(children[n]) do
                local pos = child.insert_index
                if pos and pos >= 0 and pos < #ordered_children then
                    table.insert(ordered_children, pos + 1, child)
                else
                    table.insert(ordered_children, child)
                end
            end
            for _, child in ipairs(ordered_children) do
                walk(child)
            end
        end
    end
    walk(tree)
    for _, n in ipairs(tree) do
        walk(n)
    end
    return ordered
end

function M.grid(parent)
    return parent.kind == "QGridLayout" or parent.kind == "QFormLayout"
end

function M.conflict(tree, parent, row, col, rs, cs)
    for _, n in ipairs(tree) do
        if
            n.parent == parent
            and n.row
            and n.column
            and row < n.row + n.rowspan
            and n.row < row + (rs or 1)
            and col < n.column + n.colspan
            and n.column < col + (cs or 1)
        then
            return n
        end
    end
end

function M.default_cell(tree, parent)
    -- Jump past overlapping row spans without allocating a dense grid.
    local row = 0
    while true do
        local left = M.conflict(tree, parent, row, 0)
        if not left then
            return row, 0
        end
        local right = M.conflict(tree, parent, row, 1)
        if not right then
            return row, 1
        end
        row = math.min(left.row + left.rowspan, right.row + right.rowspan)
    end
end

return M
