-- The draft lives only in this panel until the final confirmation.
local M = {}
local api = vim.api
local L = require("qt-assistant.core.widget_layout")
local gen = require("qt-assistant.core.widget_insert")
local icons = require("qt-assistant.core.widget_icons")
local ns = api.nvim_create_namespace("qt-widget-panel")

local function fit(value, width)
    local s = tostring(value or ""):gsub("[\r\n\t]", " ")
    local chars = vim.fn.strchars(s)
    if chars > width then
        s = vim.fn.strcharpart(s, 0, width)
    end
    if vim.fn.strdisplaywidth(s) > width or chars > width then
        while #s > 0 and vim.fn.strdisplaywidth(s) >= width do
            s = vim.fn.strcharpart(s, 0, vim.fn.strchars(s) - 1)
        end
        s = s .. "…"
    end
    return s .. string.rep(" ", math.max(0, width - vim.fn.strdisplaywidth(s)))
end

local Structure = require("qt-assistant.core.widget_structure")

local function set_parent(state, parent, tree)
    state.parent = parent
    state.grid_row, state.grid_col, state.rowspan, state.colspan = nil, nil, 1, 1
    state.x, state.y = nil, nil
    if L.grid(parent) then
        state.grid_row, state.grid_col = L.default_cell(tree, parent)
    elseif
        not gen.box(parent.kind)
        and not gen.box(state.kind)
        and parent.kind ~= "QSplitter"
        and parent.kind ~= "QToolBar"
        and parent.kind ~= "QMainWindow"
    then
        state.x, state.y = 0, 0
    end
end

function M.validate(tree, state)
    if not (state.name or ""):match("^[%a_][%w_]*$") then
        return "请输入有效的 objectName"
    end
    for _, n in ipairs(tree) do
        if n.name == state.name or n.props.objectName == state.name then
            return "名称已存在 · " .. state.name
        end
        if
            state.parent.kind == "QMainWindow"
            and state.kind ~= "QToolBar"
            and (
                n.name == state.name .. "CentralWidget"
                or (not gen.box(state.kind) and n.name == state.name .. "Layout")
            )
        then
            return "自动生成的容器名称已存在 · " .. n.name
        end
    end
    if not gen.box(state.kind) and ((state.width or "") ~= "" or (state.height or "") ~= "" or state.x) then
        if
            not (
                tonumber(state.width)
                and tonumber(state.height)
                and tonumber(state.width) > 0
                and tonumber(state.height) > 0
            )
        then
            return "宽度和高度需要成对填写正整数"
        end
    end
    if L.grid(state.parent) then
        if state.parent.kind == "QFormLayout" and state.grid_col > 1 then
            return "表单列只能是 0 或 1"
        end
        local occupied = L.conflict(tree, state.parent, state.grid_row, state.grid_col, state.rowspan, state.colspan)
        if occupied then
            return "位置已被占用 · " .. (occupied.name or occupied.kind)
        end
    end
end

local function fields(state)
    local result = {}
    local function field(key, label, typ)
        result[#result + 1] = { key = key, label = label, typ = typ }
    end
    field("name", "objectName")
    if not gen.box(state.kind) then
        if state.has_text then
            field("text", state.kind == "QGroupBox" and "标题" or "文本")
        end
        field("tooltip", "工具提示")
        field("width", "宽度", "size")
        field("height", "高度", "size")
        field("enabled", "启用", "bool")
        field("visible", "可见", "bool")
    end
    field("parent", "父级", "parent")
    if L.grid(state.parent) then
        field("grid_row", "行 row", "int")
        field("grid_col", "列 column", "int")
        if state.parent.kind == "QGridLayout" then
            field("rowspan", "跨行", "span")
            field("colspan", "跨列", "span")
        end
    elseif state.x then
        field("x", "横坐标 x", "int")
        field("y", "纵坐标 y", "int")
    end
    field("properties", "全部属性", "properties")
    field("next", "确认插入", "next")
    return result
end

-- Lay out a bounded viewport around the selected cell. Show the original
-- zero-based coordinates even for sparse grids with very large indices.
local cell_height = 3
local header_height = 2
local function diagram(tree, parent, state, focus, width, maxrows, icon, live)
    local grid = L.grid(parent)
    local horizontal = parent.kind == "QHBoxLayout" or parent.kind == "QSplitter" or parent.kind == "QToolBar"
    local cells, count, cols, rows, fr, fc = {}, 0, 1, 1, 0, 0
    local function add(n, r, c, rs, cs)
        if not grid then
            r, c = horizontal and 0 or count, horizontal and count or 0
        end
        count = count + 1
        if not r or not c then
            return
        end
        local selected = focus == n
        if selected then
            fr, fc = r, c
        end
        cols, rows = math.max(cols, c + cs), math.max(rows, r + rs)
        cells[#cells + 1] = { node = n, r = r, c = c, rs = rs, cs = cs, selected = selected }
    end
    local position, dynamic
    local function draft()
        if focus then
            return
        end
        focus = state
        add(state, state.grid_row, state.grid_col, state.rowspan, state.colspan)
        position = count
    end
    for _, n in ipairs(tree) do
        if n.parent == parent then
            if state.mode == "ui" and (n.element == "cpp" or n.placement or n.element == "action") then
                draft()
            end
            add(n, n.row, n.column, n.rowspan, n.colspan)
            if n.dynamic then
                dynamic = true
            end
        end
    end
    draft()
    local shown = math.min(cols, math.max(1, math.floor((width - 5) / 14)))
    local first = math.max(0, math.min(cols - shown, fc - math.floor(shown / 2)))
    local top = math.max(0, math.min(rows - maxrows, fr - math.floor(maxrows / 2)))
    local cw = math.floor((width - 5) / shown) - 2
    local result = {}
    for r = top, math.min(rows - 1, top + maxrows - 1) do
        local a, b, d = "     ", fit(" " .. r, 5), "     "
        local function at(col)
            local occupant
            for _, cell in ipairs(cells) do
                if r >= cell.r and r < cell.r + cell.rs and col >= cell.c and col < cell.c + cell.cs then
                    occupant = cell
                    if cell.selected then
                        break
                    end
                end
            end
            return occupant
        end
        local col = first
        while col < first + shown do
            local occupant = at(col)
            local last = col
            while occupant and last + 1 < first + shown and at(last + 1) == occupant do
                last = last + 1
            end
            local size = (cw + 2) * (last - col + 1) - 2
            local n = occupant and occupant.node
            local label = "·"
            if n then
                local props = occupant.selected and live or n.preview_props or n.props or n
                local text = props.text or props.title or props.windowTitle or props.plainText
                if n.element == "cpp" and not (occupant.selected and live) then
                    text = Structure.content(n)
                end
                if not text or text == "" then
                    text = props.placeholderText
                end
                if not text and n == state and not live and state.properties then
                    text = state.properties.placeholderText or state.properties.plainText
                end
                if text then
                    text = text:gsub("[\r\n\t]", " ")
                end
                local prefix = occupant.selected and (n == state and "+ " or "› ") or ""
                if r ~= occupant.r or col ~= occupant.c then
                    prefix = prefix .. "↳ "
                end
                local glyph = icon(n, header_height + #result + 2, #b + #"│" + #prefix, occupant.selected)
                if occupant.selected and live then
                    if props.checked then
                        glyph = props.checked == "true" and "☑" or "☐"
                    end
                    if props.visible == "false" then
                        glyph = "◌"
                    end
                end
                label = prefix .. glyph .. " " .. ((text and text:find("%S")) and text or n.display_name or n.name or n.kind)
            end
            local cap = grid and (" " .. col .. (last > col and "-" .. last or "") .. " ") or ""
            a = a .. "╭" .. cap .. string.rep("─", math.max(0, size - #cap)) .. "╮"
            b = b .. "│" .. fit(label, size) .. "│"
            d = d .. "╰" .. string.rep("─", size) .. "╯"
            col = last + 1
        end
        vim.list_extend(result, { a, b, d })
    end
    local function hit(line, x)
        local r = top + math.floor((line - 1) / cell_height)
        local c = first + math.floor((x - 6) / (cw + 2))
        if line < 1 or line > #result or c < first or c >= first + shown then
            return
        end
        for _, cell in ipairs(cells) do
            if r >= cell.r and r < cell.r + cell.rs and c >= cell.c and c < cell.c + cell.cs then
                return cell.node
            end
        end
        if grid then
            return nil, r, c
        end
    end
    local range
    if grid and (rows > maxrows or cols > shown) then
        local parts = {}
        if rows > maxrows then
            parts[#parts + 1] = ("行 %d–%d / %d"):format(top, math.min(rows - 1, top + maxrows - 1), rows)
        end
        if cols > shown then
            parts[#parts + 1] = ("列 %d–%d / %d"):format(first, first + shown - 1, cols)
        end
        range = "可见" .. table.concat(parts, "   ")
    elseif not grid and count > (horizontal and shown or maxrows) then
        local start = horizontal and first or top
        range = ("第 %d–%d/%d 项"):format(
            start + 1,
            math.min(count, start + (horizontal and shown or maxrows)),
            count
        )
    end
    return result, position, dynamic, hit, range
end

local function default_name(tree, kind)
    local stem = kind:gsub("^Q", ""):gsub("^%u", string.lower)
    local used = {}
    for _, n in ipairs(tree) do
        used[n.name or ""] = true
        used[n.props.objectName or ""] = true
    end
    local name, i = stem, 1
    while used[name] do
        i = i + 1
        name = stem .. i
    end
    return name
end

-- Standalone property editing uses the same layout, tree and selection
-- as insertion, but never needs a valid insertion target or a fake draft.
function M.inspect(ctx, tree, node, mode)
    M.open(ctx, { inspect = node, kind = node.kind, mode = mode, parent = node.parent or node }, tree)
end

function M.open(ctx, state, tree, kinds, continue)
    local function warn(text)
        vim.notify("QtWidgets: " .. text, vim.log.levels.WARN)
    end
    local instances = require("qt-assistant.core.widget_instances")
    if not state.inspect then tree = instances.expand(tree) end
    local simulation = require("qt-assistant.core.widget_simulation")
    if not state.inspect then simulation.bind(tree, ctx) end
    local outline = Structure.new(tree)
    local choices, targets, other = {}, {}
    local function configure(mode, entry, fallback)
        local options, dest = outline:targets(mode, entry.kind)
        local alternate = mode == "cpp" and "ui" or "cpp"
        local alternatives, alt_dest = outline:targets(alternate, entry.kind)
        if #options == 0 then
            if not fallback or #alternatives == 0 then
                return warn("没有可用的父布局或容器")
            end
            options, alternatives, mode = alternatives, options, alternate
            dest = alt_dest
        end
        choices, targets, other = options, dest, #alternatives > 0 and alternate or nil
        local preferred = state.parent or state.preferred
        if preferred and not outline.roles[preferred] and outline.index[preferred] then
            preferred = preferred.parent
        end
        local initial = targets[choices[1]]
        for _, n in ipairs(choices) do
            if not gen.box(initial.kind) and gen.box(targets[n].kind) then
                initial = targets[n]
            end
            if preferred and n.path == preferred.path then
                initial = targets[n]
                break
            end
        end
        if not state.name or state.name == default_name(tree, state.kind) then
            state.name = default_name(tree, entry.kind)
        end
        local reset = initial ~= state.parent or gen.box(state.kind) ~= gen.box(entry.kind)
        if state.kind ~= entry.kind then
            state.properties = nil
        end
        state.mode, state.kind, state.has_text = mode, entry.kind, entry.text
        if not entry.text then
            state.text = ""
        end
        if reset then
            set_parent(state, initial, tree)
        end
        return true
    end
    if not state.inspect and not configure(state.mode, { kind = state.kind, text = state.has_text }, true) then
        return
    end
    local preview = false
    local side, cursor, selected = 1, 1, 1
    if state.inspect then
        side, selected = 2, outline.index[state.inspect]
    end
    local editor
    local bufs, wins = {}, {}
    local resize, closed
    local function close()
        if closed then
            return
        end
        closed = true
        if resize then
            pcall(api.nvim_del_autocmd, resize)
        end
        for _, win in ipairs(wins) do
            if api.nvim_win_is_valid(win) then
                api.nvim_win_close(win, true)
            end
        end
        if editor and api.nvim_buf_is_valid(bufs[1]) then
            api.nvim_buf_delete(bufs[1], { force = true })
        end
    end
    local function geometry()
        local w, h = vim.o.columns, vim.o.lines
        -- Reserve the border columns before sharing space between the two panes.
        local available = w - 6
        local left = math.floor(available * (preview and 0.36 or 0.44))
        local height = math.max(5, h - 5)
        local narrow = w < (editor and 68 or 74)
        for i = 1, 2 do
            local width = narrow and math.max(12, w - 4) or (i == 1 and left or available - left)
            local title = i == 1 and " 控件属性 " or (preview and " 代码预览 · v 返回 " or " 布局预览 ")
            local active = editor and (editor.browsing and 2 or 1) or (preview and 2 or side)
            if editor and i == 1 then
                title = " 属性 · " .. editor.kind .. " "
            end
            local opts = {
                relative = "editor",
                row = math.max(0, math.floor((h - height - 3) / 2)),
                col = (narrow or i == 1) and 1 or left + 3,
                width = width,
                height = height,
                style = "minimal",
                border = "rounded",
                title = title,
                title_pos = "center",
                zindex = active == i and 61 or 60,
                footer = i == 1 and " e 属性  s 插入  a 连加  v 预览 "
                    or (
                        preview and " Ctrl-d/u 翻页  v 返回 " or " Tab 切换  o 总览/全部  p 父级  q 取消 "
                    ),
            }
            if editor then
                opts.footer = i == 1 and " s 应用  v 差异  r 重置  q 取消 "
                    or (side == 1 and " Tab 切换属性和布局 " or " Tab 切换  j/k 选控件  ↵ 编辑 ")
            end
            if not wins[i] then
                local buf = api.nvim_create_buf(false, true)
                bufs[i] = buf
                vim.bo[buf].bufhidden = "wipe"
                vim.bo[buf].filetype = "qt_widget_panel"
                vim.b[buf].snacks_scroll = false
                wins[i] = api.nvim_open_win(buf, i == 1, opts)
                vim.wo[wins[i]].wrap = false
                vim.wo[wins[i]].scrolloff = 0
                vim.wo[wins[i]].cursorline = i == 1
                api.nvim_create_autocmd("WinClosed", {
                    pattern = tostring(wins[i]),
                    once = true,
                    callback = function()
                        if not closed then
                            vim.schedule(close)
                        end
                    end,
                })
            else
                api.nvim_win_set_config(wins[i], opts)
            end
        end
    end
    local function paint(i, lines, line, marks)
        local buf = bufs[i]
        local width = api.nvim_win_get_width(wins[i])
        local details = i == 1 and side == 2
        vim.wo[wins[i]].wrap = details or (i == 2 and preview)
        if details then
            for j, v in ipairs(lines) do
                lines[j] = v:gsub("[\r\n\t]", " ")
            end
        elseif not (i == 2 and preview) then
            for j, v in ipairs(lines) do
                lines[j] = fit(v, width):gsub("%s+$", "")
            end
        end
        vim.bo[buf].modifiable = true
        api.nvim_buf_set_lines(buf, 0, -1, false, lines)
        vim.bo[buf].modifiable = false
        api.nvim_buf_clear_namespace(buf, ns, 0, -1)
        for r, v in ipairs(lines) do
            local hl = v:find("^ !") and "DiagnosticWarn"
                or v:find("^ ●") and "Title"
                or v:find("^ ▶") and "DiagnosticOk"
                or v:find("^ ›") and "Directory"
            if hl then
                api.nvim_buf_set_extmark(buf, ns, r - 1, 0, { end_col = #v, hl_group = hl })
            end
            local a = v:find("│+ ", 1, true) or v:find("│› ", 1, true)
            if a then
                local b = v:find("│", a + 3, true)
                if b then
                    api.nvim_buf_set_extmark(buf, ns, r - 1, a + 2, { end_col = b - 1, hl_group = "IncSearch" })
                end
            end
        end
        for _, mark in ipairs(marks or {}) do
            local stop = mark.col + #mark.text
            if lines[mark.row] and lines[mark.row]:sub(mark.col + 1, stop) == mark.text then
                api.nvim_buf_set_extmark(
                    buf,
                    ns,
                    mark.row - 1,
                    mark.col,
                    { end_col = stop, hl_group = mark.hl, priority = 120 }
                )
            end
        end
        api.nvim_win_set_cursor(wins[i], { math.min(#lines, line), 0 })
    end
    local active, inspect_offset = {}, 0
    local hit, tree_rows
    local expanded, visible, rank = {}, {}, {}
    local compact, manual, page
    local function draw()
        if closed then
            return
        end
        local focus = side == 2 and tree[selected] or nil
        local parent = focus and (outline.roles[focus] and focus or focus.parent or focus) or state.parent
        local height, width = api.nvim_win_get_height(wins[2]), api.nvim_win_get_width(wins[2])
        local maxrows = math.max(1, math.floor((height - header_height - 4) / (cell_height + 2)))
        compact = manual
        if compact == nil then
            compact = state.mode ~= "cpp" and #tree > height - header_height - 1 - cell_height * maxrows
        end
        if compact and focus and not outline.groups[focus] and focus.parent then
            expanded[focus.parent] = true
        end
        visible = outline:rows(compact, expanded)
        rank = {}
        local last_child = {}
        for at, index in ipairs(visible) do
            rank[index] = at
            local node = tree[index]
            if node.parent then
                last_child[node.parent] = node
            end
        end
        if compact then
            maxrows = math.max(1, math.min(maxrows, math.floor((height - header_height - 1 - #visible) / cell_height)))
        end
        local left
        if not editor and focus then
            left = {
                " ● " .. focus.kind .. (outline.roles[focus] and " · " .. outline.roles[focus] or ""),
                "   " .. (focus.display_name or focus.name or "—"),
                "   " .. vim.fs.basename(focus.element == "cpp" and ctx.cpp or ctx.ui) .. ":" .. focus.start_line,
            }
            if focus.dynamic then
                left[#left + 1] = "   运行时确定位置"
            elseif focus.row and focus.column then
                left[#left + 1] = ("   行 %d  列 %d  ·  %d × %d"):format(
                    focus.row,
                    focus.column,
                    focus.rowspan,
                    focus.colspan
                )
            end
            left[#left + 1] = ""
            local shown = focus.preview_props or focus.props
            for _, k in ipairs(vim.fn.sort(vim.tbl_keys(shown))) do
                local from = focus.prop_lines and focus.prop_lines[k]
                left[#left + 1] = " " .. k .. " = " .. shown[k] .. (from and ("  · cpp:" .. from) or "")
            end
            if not next(shown) then
                left[#left + 1] = " 未显式设置属性"
            end
            left[#left + 1] = ""
            if targets[focus] then
                local dest = targets[focus]
                left[#left + 1] = " ↵ 插入到 " .. (dest.name or dest.kind)
            end
            if outline.leaf[focus] then
                left[#left + 1] = " 空格 展开/收起直属控件"
            end
            left[#left + 1] = focus.instance and " e 预览属性 t 文本 V 模拟 R 还原" or " e 编辑属性 · Tab 返回草稿"
        elseif not editor then
            active = fields(state)
            cursor = math.max(1, math.min(cursor, #active))
            local path = state.mode == "ui" and ctx.ui or ctx.cpp
            left = { " ● " .. state.kind .. "  ·  " .. vim.fs.basename(path), " 1按钮 2标签 3输入 b更多" }
            for i, f in ipairs(active) do
                local value = state[f.key]
                if f.typ == "parent" then
                    value = state.parent.name or state.parent.kind
                elseif f.typ == "bool" then
                    value = value == false and "否" or "是"
                elseif f.typ == "properties" then
                    value = "e  ·  " .. vim.tbl_count(state.properties or {}) .. " 项扩展"
                elseif f.typ == "next" then
                    value = "s"
                elseif not value or value == "" then
                    value = "—"
                end
                left[#left + 1] = (i == cursor and " › " or "   ") .. fit(f.label, 12) .. tostring(value)
            end
            left[#left + 1] = ""
            local err = M.validate(tree, state)
            left[#left + 1] = err and (" ! " .. err)
                or ((state.has_text and " t 改文本  " or " ") .. "↵ 编辑  p 布局")
            left[#left + 1] = (other and (" m 切换到 " .. (other == "cpp" and "C++" or ".ui") .. "  ") or " ")
                .. ((ctx.cpp and not gen.box(state.kind)) and "S 插入并绑定" or "q 取消")
            left[#left + 1] = state.x and " 坐标、尺寸单位为像素"
                or " 尺寸为最小值 · 行列从 0 开始"
        end
        local marks = {}
        local function icon(node, row, col, selected)
            local text, hl = icons.get(node.kind, outline.roles[node])
            if not selected then
                marks[#marks + 1] = { row = row, col = col, text = text, hl = hl }
            end
            return text
        end
        local live = editor and editor.live or (focus and focus.preview_props)
        local chart, position, dynamic, cell_at, range = diagram(tree, parent, state, focus, width, maxrows, icon, live)
        hit, tree_rows = cell_at, {}
        -- Keep the active parent visible when the full breadcrumb is too wide.
        local path = parent.path:gsub(" └ ", " › ")
        if vim.fn.strdisplaywidth(path) > width - 4 then
            path = "… › " .. (parent.name or parent.kind)
        end
        local right = { " ● " .. path }
        local n = focus or state
        local r, c = n.row or n.grid_row, n.column or n.grid_col
        local detail
        if not focus and parent.kind == "QMainWindow" and state.kind ~= "QToolBar" then
            detail = "同时创建中心控件和布局"
        elseif focus and parent == focus then
            detail = outline.roles[focus] or focus.kind
        elseif r and c then
            detail = ("行 %d  列 %d"):format(r, c)
            if n.rowspan > 1 or n.colspan > 1 then
                detail = detail .. ("  ·  跨 %d 行 × %d 列"):format(n.rowspan, n.colspan)
            end
        elseif n.x then
            detail = ("x=%d  y=%d  ·  %s × %s px"):format(n.x, n.y, n.width, n.height)
        elseif n.props and n.props.geometry then
            detail = n.props.geometry
        else
            detail = focus and (n.name or n.kind) or ("插入第 %d 项"):format(position)
        end
        right[2] = "   " .. (range or detail)
        if live then
            local info = { right[2] }
            if live.geometry then
                table.insert(info, live.geometry)
            elseif live.minimumSize then
                table.insert(info, "最小 " .. live.minimumSize)
            end
            if live.visible == "false" then
                table.insert(info, "隐藏")
            end
            if live.enabled == "false" then
                table.insert(info, "禁用")
            end
            if live.readOnly == "true" then
                table.insert(info, "只读")
            end
            if live.spacing then
                table.insert(info, "间距 " .. live.spacing)
            end
            if live.contentsMargins then
                table.insert(info, "边距 " .. live.contentsMargins)
            end
            right[2] = table.concat(info, " · ")
        end
        vim.list_extend(right, chart)
        if dynamic then
            right[#right + 1] = " ! 部分位置由运行时决定，无法检查这些位置是否重叠"
        end
        local limit = math.max(1, height - #right - 1)
        page = limit
        local current = rank[side == 1 and outline.index[state.parent] or selected] or 1
        local first = math.max(1, math.min(#visible - limit + 1, current - math.floor(limit / 2)))
        local last = math.min(#visible, first + limit - 1)
        local summary = compact and "父级总览" or "全部控件"
        if first > 1 or last < #visible then
            summary = summary .. ("   %d–%d / %d"):format(first, last, #visible)
        elseif compact then
            summary = summary .. ("  ·  显示 %d / %d"):format(#visible, #tree)
        end
        right[#right + 1] = " ● " .. summary
        local target = #right + current - first + 1
        for i = first, last do
            local it = tree[visible[i]]
            local row = #right + 1
            tree_rows[row] = visible[i]
            local prefix = i == current and " ▶ " or "   "
            -- Draw just the visible ancestry, including continuation guides
            -- when other siblings are below the current viewport.
            local guides = {}
            local node = it
            while node.parent and #guides < math.floor(width / 8) do
                local last_sibling = last_child[node.parent] == node
                local branch = node == it and (last_sibling and "└─" or "├─")
                    or (last_sibling and "  " or "│ ")
                table.insert(guides, 1, branch)
                node = node.parent
            end
            local guide = table.concat(guides)
            if guide ~= "" then
                marks[#marks + 1] = { row = row, col = #prefix, text = guide, hl = "Comment" }
                prefix = prefix .. guide .. " "
            end
            local glyph = icon(it, row, #prefix, i == current)
            local count = compact and outline.leaf[it]
            local suffix = count and ("  " .. (expanded[it] and "▾ " or "▸ ") .. count) or ""
            right[row] = prefix .. glyph .. " " .. outline:label(it) .. suffix
        end
        if left then
            paint(1, left, focus and 1 + inspect_offset or cursor + 2)
        end
        if preview then
            local err = M.validate(tree, state)
            local plan
            if not err then
                plan, err = gen.plan(ctx, state)
            end
            right = err and { " ! " .. err }
                or {
                    " ● "
                        .. vim.fs.basename(state.mode == "ui" and ctx.ui or ctx.cpp)
                        .. "  ·  第 "
                        .. plan.child_start
                        .. " 行",
                    "",
                }
            if plan then
                vim.list_extend(right, plan.preview)
            end
        end
        paint(2, right, side == 2 and target or 1, not preview and marks or nil)
    end
    local function switch(to, index)
        preview = false
        side = to
        if index then
            selected = index
        elseif to == 2 then
            for i, n in ipairs(tree) do
                if n == state.parent then
                    selected = i
                end
            end
        end
        inspect_offset = 0
        geometry()
        api.nvim_set_current_win(wins[to])
        draw()
    end
    local function choose()
        vim.ui.select(choices, {
            prompt = "选择父级",
            format_item = function(n)
                local dest = targets[n]
                return icons.get(n.kind, outline.roles[n])
                    .. " "
                    .. outline.roles[n]
                    .. "  "
                    .. n.path
                    .. (dest ~= n and (" → " .. (dest.name or dest.kind)) or "")
            end,
        }, function(n)
            if closed or not n then
                return
            end
            set_parent(state, targets[n], tree)
            switch(1)
        end)
    end
    local function submit(action)
        local err = M.validate(tree, state)
        if not err then
            local _
            _, err = gen.plan(ctx, state)
        end
        if err then
            return warn(err)
        end
        close()
        continue(action)
    end
    local function change_kind(entry)
        if closed or not entry then
            return
        end
        if configure(state.mode, entry) then
            cursor = 1
            draw()
        end
    end
    local function pick_kind()
        local options = vim.list_slice(kinds, 1)
        options[#options + 1] = { manual = true, label = "输入自定义控件类名…" }
        vim.ui.select(options, {
            prompt = "选择控件或布局",
            format_item = function(entry)
                return entry.kind and (icons.get(entry.kind) .. "  " .. entry.kind .. "  " .. entry.label)
                    or entry.label
            end,
        }, function(entry)
            if closed or not entry then
                return
            end
            if not entry.manual then
                return change_kind(entry)
            end
            vim.ui.input({ prompt = "控件类名" }, function(value)
                if closed or not value then
                    return
                end
                local kind = vim.trim(value)
                if not kind:match("^[%a_][%w_]*$") then
                    return warn("请输入有效的控件类名")
                end
                for _, item in ipairs(kinds) do
                    if item.kind == kind then
                        return change_kind(item)
                    end
                end
                change_kind({ kind = kind })
            end)
        end)
    end
    local function focus_pane(layout)
        editor.browsing = layout
        geometry()
        api.nvim_set_current_win(wins[layout and 2 or 1])
    end
    local select_property_node
    local function properties(browse)
        local host = {}
        function host.attach(buf, kind)
            editor = host
            host.kind = kind
            preview = false
            vim.bo[bufs[1]].bufhidden = "hide"
            api.nvim_win_set_buf(wins[1], buf)
            focus_pane(browse == true)
            return wins[1]
        end
        function host.update(values, dirty)
            if closed or editor ~= host then
                return
            end
            host.live, host.dirty = values, dirty
            draw()
        end
        function host.layout()
            focus_pane(true)
        end
        function host.pick(mouse)
            if mouse.winid == wins[2] then
                local x = mouse.screencol - api.nvim_win_get_position(wins[2])[2] - 1
                local n = hit(mouse.line - header_height, x)
                select_property_node(tree_rows[mouse.line] or outline.index[n])
            end
            focus_pane(false)
        end
        function host.detach()
            if closed or editor ~= host then
                return
            end
            if state.inspect then
                return close()
            end
            editor = nil
            api.nvim_win_set_buf(wins[1], bufs[1])
            vim.bo[bufs[1]].bufhidden = "wipe"
            switch(side, selected)
        end
        local props = require("qt-assistant.core.property_editor")
        if side == 2 then
            local n = tree[selected]
            if n.instance then return simulation.inspect(n, draw) end
            if n.element == "action" or n.spacer then
                return warn("请选择控件或布局")
            end
            props.existing(host, ctx, n, state.mode, not state.inspect and function()
                close()
                require("qt-assistant.core.widgets").insert(
                    ctx[state.mode],
                    state.parent,
                    { kind = state.kind, text = state.has_text },
                    state
                )
            end or nil)
        else
            props.draft(host, state)
        end
    end
    -- Never switch a property draft to another object implicitly.
    function select_property_node(index)
        if not index or side ~= 2 or index == selected then
            return
        end
        if editor.dirty then
            focus_pane(false)
            return warn("请先应用或撤回当前属性改动")
        end
        local node = tree[index]
        if node and node.instance then return warn("请退出属性编辑后查看循环实例") end
        if not node or node.spacer or node.element == "action" then
            return
        end
        selected = index
        properties(true)
    end
    local function edit()
        if side == 2 then
            local node = tree[selected]
            if node.instance then return simulation.inspect(node, draw) end
            if not outline.roles[node] then
                node = node.parent
            end
            if targets[node] then
                set_parent(state, targets[node], tree)
                return switch(1)
            end
            return warn("这个控件没有可用的父布局")
        end
        local f = active[cursor]
        if f.typ == "properties" then
            return properties()
        end
        if f.typ == "parent" then
            return choose()
        end
        if f.typ == "next" then
            return submit()
        end
        if f.typ == "bool" then
            state[f.key] = state[f.key] == false
            return draw()
        end
        vim.ui.input({ prompt = f.label .. "：", default = tostring(state[f.key] or "") }, function(value)
            if closed or not value then
                return
            end
            if f.typ == "size" or f.typ == "int" or f.typ == "span" then
                if not (value == "" and f.typ == "size") then
                    if
                        not value:match("^%d+$")
                        or tonumber(value) > 16777215
                        or (f.typ ~= "int" and tonumber(value) == 0)
                    then
                        return warn("请输入有效整数")
                    end
                    value = tonumber(value)
                end
            end
            state[f.key] = value
            draw()
        end)
    end
    local function click()
        local mouse = vim.fn.getmousepos()
        if mouse.winid ~= wins[1] and mouse.winid ~= wins[2] then
            return
        end
        local x = mouse.screencol - api.nvim_win_get_position(mouse.winid)[2] - 1
        if mouse.winid == wins[1] then
            if side == 2 then
                return switch(1)
            end
            if mouse.line == 2 then
                if x >= 2 and x < 20 then
                    return change_kind(kinds[math.floor((x - 2) / 6) + 1])
                end
                return pick_kind()
            end
            local index = mouse.line - 2
            if active[index] then
                cursor = index
                draw()
                edit()
            end
        elseif preview then
            switch(1)
        elseif tree_rows[mouse.line] then
            switch(2, tree_rows[mouse.line])
        else
            local node, r, c = hit(mouse.line - header_height, x)
            if node == state then
                return switch(1)
            end
            if node then
                for index, n in ipairs(tree) do
                    if n == node then
                        return switch(2, index)
                    end
                end
            elseif side == 1 and r and c then
                state.grid_row, state.grid_col = r, c
                draw()
            end
        end
    end
    geometry()
    resize = api.nvim_create_autocmd("VimResized", {
        callback = function()
            if not closed then
                geometry()
                if editor then
                    editor.redraw()
                else
                    draw()
                end
            end
        end,
    })
    for i, buf in ipairs(bufs) do
        local function map(key, fn)
            vim.keymap.set("n", key, function()
                if not editor then
                    return fn()
                end
                if key == "<LeftMouse>" then
                    return editor.pick(vim.fn.getmousepos())
                end
                local steps = {
                    j = 1,
                    k = -1,
                    ["<Down>"] = 1,
                    ["<Up>"] = -1,
                    ["<PageDown>"] = page,
                    ["<PageUp>"] = -page,
                    gg = -#visible,
                    G = #visible,
                }
                local delta = steps[key]
                if delta and side == 2 then
                    local at = math.max(1, math.min(#visible, (rank[selected] or 1) + delta))
                    while visible[at] and (tree[visible[at]].spacer or tree[visible[at]].element == "action") do
                        at = at + (delta > 0 and 1 or -1)
                    end
                    return select_property_node(visible[at])
                end
                focus_pane(false)
            end, { buffer = buf, nowait = true, silent = true })
        end
        local function move(delta)
            if side == 1 then
                cursor = cursor + delta
            else
                selected = visible[math.max(1, math.min(#visible, (rank[selected] or 1) + delta))]
                inspect_offset = 0
            end
            draw()
        end
        map("j", function()
            move(1)
        end)
        map("<Down>", function()
            move(1)
        end)
        map("k", function()
            move(-1)
        end)
        map("<Up>", function()
            move(-1)
        end)
        map("<Tab>", function()
            switch(3 - side)
        end)
        map("<CR>", edit)
        map("e", properties)
        map("<LeftMouse>", click)
        map("p", choose)
        map("o", function()
            manual = not compact
            preview = false
            expanded = {}
            if manual and side == 2 and not outline.groups[tree[selected]] then
                selected = outline.index[tree[selected].parent] or outline.index[state.parent]
            end
            switch(side, selected)
        end)
        map("q", close)
        map("<Esc>", close)
        if i == 1 then
            map("s", submit)
            for _, key in ipairs({ "<C-d>", "<C-u>" }) do
                map(key, function()
                    if preview then
                        api.nvim_win_call(wins[2], function()
                            vim.cmd.normal({
                                args = { api.nvim_replace_termcodes(key, true, false, true) },
                                bang = true,
                            })
                        end)
                    end
                end)
            end
            map("a", function()
                submit("again")
            end)
            map("S", function()
                if not ctx.cpp or gen.box(state.kind) then
                    return warn("请选择有配套 C++ 文件的控件")
                end
                submit("bind")
            end)
            map("t", function()
                if not state.has_text then
                    return warn("该控件没有文本属性")
                end
                cursor = 2
                edit()
            end)
            map("b", pick_kind)
            for index = 1, 3 do
                map(tostring(index), function()
                    change_kind(kinds[index])
                end)
            end
            map("m", function()
                if not other then
                    return warn("当前文件只有一种可用的生成方式")
                end
                configure(other, { kind = state.kind, text = state.has_text })
                draw()
            end)
            map("v", function()
                preview = not preview
                geometry()
                draw()
            end)
            local function adjust(delta)
                local f = active[cursor]
                if f.typ == "bool" then
                    return edit()
                end
                if f.typ ~= "int" and f.typ ~= "span" and f.typ ~= "size" then
                    return
                end
                local minimum = f.typ == "int" and 0 or 1
                local maximum = f.key == "grid_col" and state.parent.kind == "QFormLayout" and 1 or 16777215
                state[f.key] = math.min(maximum, math.max(minimum, (tonumber(state[f.key]) or 0) + delta))
                draw()
            end
            map("<Left>", function()
                adjust(-1)
            end)
            map("<Right>", function()
                adjust(1)
            end)
        else
            for _, action in ipairs({"t", "V", "R"}) do
                map(action, function() simulation.action(tree[selected],action,draw) end)
            end
            map("<Space>", function()
                local n = tree[selected]
                if not outline.groups[n] then
                    n = n.parent
                end
                if not n then
                    return
                end
                manual = true
                expanded[n] = not expanded[n]
                selected = outline.index[n]
                inspect_offset = 0
                draw()
            end)
            map("<PageDown>", function()
                move(page)
            end)
            map("<PageUp>", function()
                move(-page)
            end)
            map("gg", function()
                move(-#visible)
            end)
            map("G", function()
                move(#visible)
            end)
            map("<C-d>", function()
                inspect_offset = math.min(inspect_offset + 8, api.nvim_buf_line_count(buf) - 1)
                draw()
            end)
            map("<C-u>", function()
                inspect_offset = math.max(inspect_offset - 8, 0)
                draw()
            end)
        end
    end
    if state.inspect then
        properties()
    else
        draw()
    end
end
return M
