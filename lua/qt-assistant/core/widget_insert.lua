local M = {}
local layout = require("qt-assistant.core.widget_layout")
local properties = require("qt-assistant.core.widget_properties")

local function xml_value(s)
    return (tostring(s):gsub("&", "&amp;"):gsub("<", "&lt;"):gsub(">", "&gt;"):gsub("\n", "&#10;"))
end
M.xml_value = xml_value
local function cpp_value(s)
    return (s:gsub("\\", "\\\\"):gsub('"', '\\"'):gsub("\n", "\\n"))
end

local function box(kind)
    return kind == "QHBoxLayout" or kind == "QVBoxLayout" or kind == "QGridLayout" or kind == "QFormLayout"
end
M.box = box

function M.xml(kind, props, parent, row, col)
    local lines = {}
    local function push(s)
        lines[#lines + 1] = s
    end
    if parent and parent.kind == "QMainWindow" and kind ~= "QToolBar" then
        -- The structure model routes existing central widgets to their own
        -- layout. A bare .ui window needs a single central widget first.
        push(('<widget class="QWidget" name="%sCentralWidget">'):format(props.name))
        local wrap = not box(kind)
        if wrap then
            push((' <layout class="QVBoxLayout" name="%sLayout">'):format(props.name))
        end
        for _, line in
            ipairs(M.xml(kind, props, wrap and { element = "layout", kind = "QVBoxLayout" } or nil, row, col))
        do
            push((wrap and "  " or " ") .. line)
        end
        if wrap then
            push(" </layout>")
        end
        push("</widget>")
        return lines
    end
    local wrapped = parent and parent.element == "layout"
    if wrapped then
        if layout.grid(parent) then
            local span = ""
            if (props.rowspan or 1) > 1 then
                span = span .. (' rowspan="%d"'):format(props.rowspan)
            end
            if (props.colspan or 1) > 1 then
                span = span .. (' colspan="%d"'):format(props.colspan)
            end
            push(('<item row="%d" column="%d"%s>'):format(row or 0, col or 0, span))
        else
            push("<item>")
        end
    end
    local indent = wrapped and " " or ""
    local tag = box(kind) and "layout" or "widget"
    push(indent .. ('<%s class="%s" name="%s">'):format(tag, kind, props.name))
    local function prop(key, typ, value)
        if value == nil or value == "" then
            return
        end
        push(indent .. (' <property name="%s"><%s>%s</%s></property>'):format(key, typ, value, typ))
    end
    if not box(kind) then
        local key = kind == "QGroupBox" and "title" or "text"
        if props.text and props.text ~= "" then
            prop(key, "string", xml_value(props.text))
        end
        if props.tooltip and props.tooltip ~= "" then
            prop("toolTip", "string", xml_value(props.tooltip))
        end
        if tonumber(props.width) and tonumber(props.height) then
            local size = ("<width>%d</width><height>%d</height>"):format(props.width, props.height)
            if props.x and props.y and not wrapped then
                prop("geometry", "rect", ("<x>%d</x><y>%d</y>"):format(props.x, props.y) .. size)
            else
                prop("minimumSize", "size", size)
            end
        end
        if props.enabled == false then
            prop("enabled", "bool", "false")
        end
        if props.visible == false then
            prop("visible", "bool", "false")
        end
    end
    for _, line in ipairs(assert(properties.generate(kind, props.properties))) do
        push(indent .. " " .. line)
    end
    push(indent .. "</" .. tag .. ">")
    if wrapped then
        push("</item>")
    end
    return lines
end

function M.cpp(kind, props, expr)
    local name, parent = props.name, props.parent
    local parent_kind = parent and parent.kind or "QVBoxLayout"
    local in_layout = box(parent_kind)
    local is_box = box(kind)
    local target = (in_layout or parent_kind == "QSplitter") and "this" or expr
    if is_box and in_layout then
        target = ""
    end
    local text = not is_box and props.text and props.text ~= "" and ('tr("' .. cpp_value(props.text) .. '"), ') or ""
    local lines = {
        ("auto *%s = new %s(%s%s);"):format(name, kind, text, target),
        ('%s->setObjectName("%s");'):format(name, name),
    }
    local function push(s)
        lines[#lines + 1] = s
    end
    if not is_box then
        if tonumber(props.width) and tonumber(props.height) then
            if props.x and props.y and not in_layout then
                push(("%s->setGeometry(%d, %d, %d, %d);"):format(name, props.x, props.y, props.width, props.height))
            else
                push(("%s->setMinimumSize(%d, %d);"):format(name, props.width, props.height))
            end
        end
        if props.tooltip and props.tooltip ~= "" then
            push(('%s->setToolTip(tr("%s"));'):format(name, cpp_value(props.tooltip)))
        end
        if props.enabled == false then
            push(name .. "->setEnabled(false);")
        end
        if props.visible == false then
            push(name .. "->setVisible(false);")
        end
    end
    vim.list_extend(lines, assert(properties.generate(kind, props.properties, name)))
    local what = is_box and "Layout" or "Widget"
    if parent_kind == "QGridLayout" then
        local extra = ""
        if (props.rowspan or 1) > 1 or (props.colspan or 1) > 1 then
            extra = (", %d, %d"):format(props.rowspan or 1, props.colspan or 1)
        end
        push(("%s->add%s(%s, %d, %d%s);"):format(expr, what, name, props.grid_row, props.grid_col, extra))
    elseif parent_kind == "QFormLayout" then
        local role = props.grid_col == 0 and "LabelRole" or "FieldRole"
        push(("%s->set%s(%d, QFormLayout::%s, %s);"):format(expr, what, props.grid_row, role, name))
    elseif parent_kind == "QMainWindow" and kind == "QToolBar" then
        push(("%s->addToolBar(%s);"):format(expr, name))
    elseif in_layout or parent_kind == "QSplitter" or parent_kind == "QToolBar" then
        push(("%s->add%s(%s);"):format(expr, what, name))
    end
    return lines, name
end

-- Replace only the closing tag's line, preserving compact XML siblings and
-- expanding an empty <layout .../> in place. C++ uses a zero-line insertion.
function M.plan(ctx, state)
    local parent = state.parent
    local ui = state.mode == "ui"
    if state.properties then
        local _, err = properties.generate(state.kind, state.properties, not ui and state.name or nil)
        if err then return nil, err end
        if state.properties.minimumSize and not state.x and tonumber(state.width) then
            return nil, "已设置 minimumSize，请清空快捷宽高或重置该属性"
        end
    end
    if parent.kind == "QToolBar" and box(state.kind) then
        return nil, "工具栏只能添加控件"
    end
    if state.kind == "QToolBar" and parent.kind ~= "QMainWindow" then
        return nil, "工具栏应挂在主窗口下"
    end
    if not ui and parent.kind == "QMainWindow" and state.kind ~= "QToolBar" then
        return nil, "请先设置主窗口的中心控件"
    end
    local source = vim.split(ui and ctx.xml or ctx.source, "\n", { plain = true })
    local at = ui and parent.end_line or parent.insert_line
    if not at or not source[at] then
        return nil, "无法确定父布局的插入位置"
    end
    local line = source[at]
    local indent = line:match("^%s*")
    local block, result = {}, {}
    if ui then
        if not parent.close_col then
            return nil, "父容器标签未闭合"
        end
        block = M.xml(state.kind, state, parent, state.grid_row, state.grid_col)
        local before, after = line:sub(1, parent.close_col), line:sub(parent.close_col + 1)
        if parent.self_closing then
            before = before:gsub("%s+$", "") .. ">"
            after = "</" .. parent.element .. ">" .. after:gsub("^/%s*>", "")
        end
        if before:find("%S") then
            result[1] = before
        end
        local first = at + #result
        for _, s in ipairs(block) do
            result[#result + 1] = indent .. " " .. s
        end
        result[#result + 1] = indent .. after
        return { start = at, stop = at, lines = result, child_start = first, preview = block }
    end
    if not parent.cpp_expr or not line:match(";%s*$") and not line:match(";%s*//") then
        return nil, "请把父布局的初始化语句放在单独一行"
    end
    block = M.cpp(state.kind, state, parent.cpp_expr)
    for _, s in ipairs(block) do
        result[#result + 1] = indent .. s
    end
    local plan = { start = at + 1, stop = at, lines = result, child_start = at + 1, preview = block }
    local builtin = state.kind == "QToolBar" or (state.builtins and state.builtins[state.kind])
    local headers = properties.includes(ctx.source,state.kind,state.properties,builtin)
    if #headers>0 then
        plan.include = table.concat(headers,"\n")
        plan.child_start = plan.child_start + #headers
        table.insert(headers,"")
        plan.preview = vim.list_extend(headers, block)
    end
    return plan
end

return M
