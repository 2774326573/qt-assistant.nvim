-- Read-only projection. The source model keeps one node per declaration.
local M = {}

local function resolve(expr, vars, lists)
    if not expr then return end
    expr = vim.trim(expr)
    if vars[expr] ~= nil then return tostring(vars[expr]) end
    local key, index = expr:match("^([%w_]+)%s*%[%s*([%w_]+)%s*%]$")
    if not key then key,index = expr:match("^([%w_]+)%.at%(%s*([%w_]+)%s*%)$") end
    local i = tonumber(vars[index])
    if i and lists[key] then return lists[key][i+1] end
end

local function project(n, parent, indices)
    local copy = vim.tbl_extend("force", {}, n)
    copy.parent, copy.instance = parent, true
    copy.labels, copy.repetitions, copy.insert_line = nil, nil, nil
    copy.props = vim.tbl_extend("force", {}, n.props)
    copy.bindings = vim.tbl_extend("force", {}, n.bindings or {})
    copy.prop_lines = vim.tbl_extend("force", {}, n.prop_lines or {})
    local vars, suffix, index = {}, "", nil
    for _, loop in ipairs(n.dimensions or {}) do
        index = indices[loop]
        suffix = suffix .. "[" .. index .. "]"
        if loop.var then
            vars[loop.var] = loop.range and n.lists[loop.range][index+1] or index
        end
    end
    copy.display_name = (n.name or n.kind) .. suffix
    if not index then return copy end
    local function value(expr) return resolve(expr, vars, n.lists) end
    local caption = value(n.argument)
    local textual = n.labels or n.base_kind == "QLabel" or n.kind:match("Button$")
    if textual and caption and not (n.loop_props or {}).text then
        copy.props.text, copy.dynamic_text, copy.bindings.text = caption, false, nil
    end
    for key, expr in pairs(n.loop_props or {}) do
        local result = value(expr)
        if result then
            copy.props[key] = result
            copy.bindings[key] = nil
            if key == "text" then copy.dynamic_text = false end
        elseif key == "text" and n.dynamic_text then
            copy.props[key] = "[动态] " .. expr
            copy.bindings[key] = expr
        end
    end
    if n.row_expr and n.col_expr then
        copy.row = copy.row or tonumber(value(n.row_expr))
        copy.column = copy.column or tonumber(value(n.col_expr))
        copy.dynamic = not copy.row or not copy.column
    end
    if n.indexed_props then
        local function apply(props)
            for key, entry in pairs(props or {}) do
                local expr = entry.value
                if entry.variable and entry.dynamic then
                    expr = expr:gsub("%f[%w_]" .. entry.variable .. "%f[^%w_]", tostring(index))
                end
                local result = entry.dynamic and value(entry.value)
                local dynamic = entry.dynamic and not result
                copy.props[key] = result or (dynamic and "[动态] " or "") .. expr
                copy.bindings[key] = dynamic and expr or nil
                copy.prop_lines[key] = entry.line
                if key == "text" then
                    copy.dynamic_text = false
                    if dynamic and n.initial_text then copy.props.text = n.initial_text .. " → " .. copy.props.text end
                end
            end
        end
        apply(n.indexed_props["*"])
        apply(n.indexed_props[index])
    end
    return copy
end

function M.expand(tree)
    local children, roots, indices = {}, {}, {}
    local found = false
    for _, n in ipairs(tree) do
        if n.dimensions then found = true end
        local group = n.parent or roots
        children[group] = children[group] or {}
        table.insert(children[group], n)
    end
    if not found then return tree end
    local result = {}
    -- Fall back to the source tree if expansion would exceed the display budget.
    local function visit(n, parent, level)
        if #result >= #tree+2048 then return false end
        local loop = n.dimensions and n.dimensions[level]
        if loop then
            if indices[loop] then return visit(n, parent, level+1) end
            if not loop.count or loop.count < 1 or loop.count > 128 then
                -- Keep the original multiplicity for runtime or oversized loops.
                local fallback = n
                if parent ~= n.parent then
                    fallback = vim.tbl_extend("force", {}, n)
                    fallback.parent, fallback.instance = parent, true
                end
                result[#result+1] = fallback
                for _, child in ipairs(children[n] or {}) do
                    if not visit(child, fallback, 1) then return false end
                end
                return true
            end
            for i = 0,loop.count-1 do
                indices[loop] = (loop.from or 0) + i*(loop.step or 1)
                if not visit(n, parent, level+1) then return false end
            end
            indices[loop] = nil
            return true
        end
        local item = n
        if n.dimensions or (parent and parent.instance) then item = project(n, parent, indices) end
        result[#result+1] = item
        for _, child in ipairs(children[n] or {}) do
            if not visit(child, item, 1) then return false end
        end
        return true
    end
    for _, root in ipairs(children[roots] or {}) do
        if not visit(root, nil, 1) then return tree end
    end
    return result
end

return M
