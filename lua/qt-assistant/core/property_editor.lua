local api = vim.api
local P = require("qt-assistant.core.widget_properties")
local Model = require("qt-assistant.core.property_model")
local Dropdown = require("qt-assistant.core.property_dropdown")
local M = {}
local ns = api.nvim_create_namespace("qt_property_editor")
local function warn(msg)
    vim.notify("QtWidgets: " .. msg, vim.log.levels.WARN)
end
local function clean(s)
    return (tostring(s):gsub("\n", "↵"):gsub("[\r\t]", " "))
end
local function edit(d, old, done)
    local prompt = (d.caption or d.name) .. " · " .. d.name
    local list = d.type == "QStringList"
    if list then
        local items = old and vim.json.decode(old) or {}
        for _, item in ipairs(items) do
            if item:find("[\r\n]") then
                list = false
            end
        end
        if list then
            old = table.concat(items, "\n")
            prompt = prompt .. " · 每行一项"
        end
    end
    if d.type == "bool" then
        local on = old == "true" or (old == nil and (d.name == "enabled" or d.name == "visible"))
        return done(on and "false" or "true")
    end
    local function submit(v)
        if v == nil then
            return
        end
        local ok, err = P.encode(d, v)
        if not ok then
            return warn(err .. "  " .. (d.hint or ""))
        end
        done(v)
    end
    if
        list
        or d.name == "styleSheet"
        or d.name == "plainText"
        or d.name == "html"
        or d.name == "markdown"
        or (old and old:find("\n"))
    then
        local parent = api.nvim_get_current_win()
        local position = api.nvim_win_get_position(parent)
        local b = api.nvim_create_buf(false, true)
        local w = api.nvim_open_win(b, true, {
            relative = "editor",
            row = position[1],
            col = position[2],
            width = api.nvim_win_get_width(parent),
            height = api.nvim_win_get_height(parent),
            border = "rounded",
            style = "minimal",
            title = " " .. prompt .. " ",
            footer = " Ctrl-s 确定 · Esc 取消 ",
            zindex = 92,
        })
        vim.wo[w].wrap = true
        vim.bo[b].bufhidden = "wipe"
        if d.name == "styleSheet" then
            vim.bo[b].filetype = "css"
        end
        api.nvim_buf_set_lines(b, 0, -1, false, vim.split(old or "", "\n", { plain = true }))
        vim.keymap.set({ "n", "i" }, "<C-s>", function()
            local lines = api.nvim_buf_get_lines(b, 0, -1, false)
            local value = list and vim.json.encode(lines) or table.concat(lines, "\n")
            vim.cmd.stopinsert()
            api.nvim_win_close(w, true)
            if api.nvim_win_is_valid(parent) then
                api.nvim_set_current_win(parent)
            end
            submit(value)
        end, { buffer = b })
        vim.keymap.set("n", "<Esc>", function()
            api.nvim_win_close(w, true)
            if api.nvim_win_is_valid(parent) then
                api.nvim_set_current_win(parent)
            end
        end, { buffer = b })
        return
    end
    vim.ui.input({ prompt = prompt .. " · " .. (d.hint or d.type), default = old or "" }, submit)
end
-- A compound value is staged as one property, so reset/undo never leave
-- an incomplete size, font or policy in the source buffer.
local parts = {
    QSize = { { "宽度", "高度" }, { "0", "0" } },
    QRect = { { "横坐标", "纵坐标", "宽度", "高度" }, { "0", "0", "100", "30" } },
    QMargins = { { "左", "上", "右", "下" }, { "-1", "-1", "-1", "-1" } },
    QFont = {
        { "字体", "字号", "粗体", "斜体" },
        { "Arial", "12", "false", "false" },
        { [3] = "bool", [4] = "bool" },
    },
    QSizePolicy = {
        { "水平策略", "垂直策略", "水平拉伸", "垂直拉伸" },
        { "Preferred", "Preferred", "0", "0" },
        { "Policy", "Policy" },
    },
    QLocale = { { "语言", "国家或地区" }, { "Chinese", "China" }, { "Language", "Country" } },
}
local function components(d, old)
    local spec = parts[d.type]
    if not spec then
        return
    end
    local values = vim.deepcopy(spec[2])
    if old then
        local sep = d.type == "QSize" and "[^x]+" or d.type == "QRect" and "%-?%d+" or "[^,]+"
        local index = 1
        for s in old:gmatch(sep) do
            values[index] = vim.trim(s)
            index = index + 1
        end
    end
    local rows = {}
    for i, label in ipairs(spec[1]) do
        local t = spec[3] and spec[3][i] or "QString"
        rows[i] = {
            name = d.name .. "." .. i,
            caption = label,
            type = t,
            enum = P.choices[t],
            parent = d,
            group = d.group,
            index = i,
            part = values[i],
        }
    end
    return rows, values
end
local function combine(t, a)
    if t == "QSize" then
        return table.concat(a, "x")
    end
    if t == "QRect" then
        return a[1] .. "," .. a[2] .. " " .. a[3] .. "x" .. a[4]
    end
    return table.concat(a, ",")
end
local function open(host, kind, name, models, mode, save)
    if not models[mode] then
        mode = models.ui and "ui" or "cpp"
    end
    if not models[mode] then
        return warn("找不到可编辑的控件或布局")
    end
    local b = api.nvim_create_buf(false, true)
    vim.bo[b].bufhidden = "wipe"
    vim.bo[b].filetype = "qt_property_editor"
    vim.b[b].snacks_scroll = false
    local w = host.attach(b, kind)
    vim.wo[w].cursorline = true
    vim.wo[w].wrap = false
    local changes, folded, rows, expanded = {}, {}, {}, {}
    local query, preview = "", false
    local dropdown
    local function current()
        return rows[api.nvim_win_get_cursor(w)[1]]
    end
    local function other()
        return mode == "ui" and "cpp" or "ui"
    end
    local function value(m, k)
        if changes[k] == false then
            return nil
        end
        return changes[k] or m.values[k]
    end
    local function draw(focus)
        if not api.nvim_buf_is_valid(b) or not api.nvim_win_is_valid(w) then
            return
        end
        local m = models[mode]
        local alt = models[other()]
        local width = api.nvim_win_get_width(w)
        local column = math.floor(width * 0.46)
        local live = vim.tbl_extend("force", {}, alt and alt.values or {}, m.values)
        for key, v in pairs(changes) do
            live[key] = v or (alt and alt.values[key] or nil)
        end
        host.update(live, next(changes) ~= nil)
        local at = api.nvim_win_get_cursor(w)[1]
        rows = {}
        local lines, marks = {}, {}
        local function line(text, hl, item)
            table.insert(lines, clean(text))
            marks[#lines] = hl
            rows[#lines] = item
            if item and item.name == (dropdown and dropdown.name or focus) then
                at = #lines
            end
        end
        line(
            "  "
                .. name
                .. "  ·  "
                .. (mode == "ui" and ".ui" or "C++")
                .. "  ·  "
                .. vim.tbl_count(changes)
                .. " 项改动"
                .. (m.draft and "  ·  新控件" or ""),
            "Title"
        )
        line(
            dropdown and dropdown.hint
                or preview and "  v 返回属性   s 应用"
                or query ~= "" and ("  / " .. query .. "  Esc 清除")
                or "  / 搜索  空格展开  u 撤回" .. (alt and "  m 切换  c 复制" or ""),
            "Comment"
        )
        if preview then
            local result, msg = Model.plan(m, changes)
            if not result then
                line("  " .. msg, "DiagnosticError")
            else
                local diff = vim.diff(m.source .. "\n", result .. "\n", { ctxlen = 2 })
                for s in diff:gmatch("[^\n]+") do
                    line(s, s:match("^%+") and "DiffAdd" or s:match("^%-") and "DiffDelete" or "Comment")
                end
            end
        else
            local groups, order = {}, {}
            for k, d in pairs(m.defs) do
                local search = (k .. " " .. (d.caption or "") .. " " .. d.group .. " " .. d.type):lower()
                if search:find(query:lower(), 1, true) then
                    local group = d.group
                    if not groups[group] then
                        groups[group] = {}
                        table.insert(order, group)
                    end
                    table.insert(groups[group], k)
                end
            end
            table.sort(order, function(a, c)
                local function rank(x)
                    return x == kind and "0" or x == "QWidget" and "2" or "1" .. x
                end
                return rank(a) < rank(c)
            end)
            local first
            for _, g in ipairs(order) do
                local keys = groups[g]
                table.sort(keys)
                local collapsed = folded[g] and query == ""
                line(
                    " " .. (collapsed and "▸ " or "▾ ") .. g .. "  (" .. #keys .. ")",
                    "Directory",
                    { group = g, name = "@" .. g }
                )
                if not collapsed then
                    for _, k in ipairs(keys) do
                        local d = m.defs[k]
                        local val = value(m, k)
                        local altval = alt and alt.values[k]
                        local label = (d.caption and d.caption .. " " or "") .. k
                        if vim.fn.strdisplaywidth(label) >= column then
                            label = k
                        end
                        if parts[d.type] then
                            label = (expanded[k] and "▾ " or "▸ ") .. label
                        end
                        local prefix = changes[k] ~= nil and " * "
                            or m.locked[k] and " ! "
                            or m.values[k] ~= nil and " ● "
                            or "   "
                        local status = changes[k] == false and "重置"
                            or val == nil and "—"
                            or val == "" and '""'
                            or val
                        if d.type == "bool" and val then
                            status = val == "true" and "☑ 是" or "☐ 否"
                        end
                        if d.enum then
                            status = status .. (dropdown and dropdown.name == k and " ▴" or " ▾")
                        end
                        if altval then
                            status = status .. "   " .. (other() == "ui" and ".ui" or "C++") .. " = " .. altval
                        end
                        if d.version then
                            status = status .. "  Qt " .. d.version .. "+"
                        end
                        if m.locked[k] then
                            status = status .. "  · " .. m.locked[k]
                        end
                        local pad = math.max(1, column - vim.fn.strdisplaywidth(label))
                        line(
                            prefix .. label .. string.rep(" ", pad) .. "│ " .. status,
                            changes[k] ~= nil and "DiagnosticOk" or m.locked[k] and "DiagnosticWarn" or nil,
                            d
                        )
                        first = first or #lines
                        if expanded[k] then
                            for _, child in ipairs(components(d, val)) do
                                local text = child.part
                                if child.type == "bool" then
                                    text = text == "true" and "☑ 是" or "☐ 否"
                                end
                                local gap = math.max(1, column - vim.fn.strdisplaywidth(child.caption) - 4)
                                line(
                                    "       "
                                        .. child.caption
                                        .. string.rep(" ", gap)
                                        .. "│ "
                                        .. text
                                        .. (
                                            child.enum
                                                and (dropdown and dropdown.name == child.name and " ▴" or " ▾")
                                            or ""
                                        ),
                                    not val and "Comment" or nil,
                                    child
                                )
                            end
                        end
                    end
                end
            end
            if #order == 0 then
                line("  未找到匹配属性，Esc 清除搜索", "DiagnosticWarn")
            end
            if at < 3 or focus == true then
                at = first or 3
            end
        end
        vim.wo[w].wrap = true
        vim.bo[b].modifiable = true
        api.nvim_buf_set_lines(b, 0, -1, false, lines)
        vim.bo[b].modifiable = false
        api.nvim_buf_clear_namespace(b, ns, 0, -1)
        for i, hl in pairs(marks) do
            api.nvim_buf_set_extmark(b, ns, i - 1, 0, { end_col = #lines[i], hl_group = hl })
        end
        api.nvim_win_set_cursor(w, { math.min(at, #lines), 0 })
        if dropdown then
            dropdown.attach()
        end
    end
    local function close()
        if api.nvim_buf_is_valid(b) then
            host.detach()
        end
    end
    local function map(key, cb)
        vim.keymap.set("n", key, function()
            if dropdown then
                return dropdown.key(key)
            end
            return cb()
        end, { buffer = b, nowait = true, silent = true })
    end
    local function toggle()
        local d = current()
        if d and d.parent then
            d = d.parent
        end
        if d and parts[d.type] then
            expanded[d.name] = not expanded[d.name]
            return draw(d.name)
        end
        if not d or query ~= "" then
            return
        end
        folded[d.group] = not folded[d.group]
        draw("@" .. d.group)
    end
    local function stage(d, v)
        if not api.nvim_win_is_valid(w) then
            return
        end
        local m = models[mode]
        local k = d.name
        if v ~= false then
            local valid, err = P.encode(d, v)
            if not valid then
                return warn(err)
            end
        end
        if m.locked[k] then
            return warn(m.locked[k])
        end
        local function set()
            if not api.nvim_win_is_valid(w) then
                return
            end
            changes[k] = v
            if v == m.values[k] or (v == false and not m.values[k]) then
                changes[k] = nil
            end
            draw(k)
        end
        if m.complex and m.complex[k] then
            return vim.ui.select(
                { "取消", "替换整个属性" },
                { prompt = "此属性有额外格式或资源，替换会移除原细节" },
                function(x)
                    if x == "替换整个属性" then
                        set()
                    end
                end
            )
        end
        set()
    end
    local function edit_value(d, old, done)
        if not d.enum then
            return edit(d, old, done)
        end
        dropdown = Dropdown.open(w, d, old, function(v)
            dropdown = nil
            draw(d.name)
            if v then
                done(v)
            end
        end)
        draw(d.name)
    end
    local function enter()
        local d = current()
        if not d then
            return
        end
        if not d.type then
            return toggle()
        end
        local m = models[mode]
        if m.locked[d.name] then
            return warn(m.locked[d.name])
        end
        if d.parent then
            local parentDef = d.parent
            return edit_value(d, d.part, function(v)
                local _, values = components(parentDef, value(m, parentDef.name))
                values[d.index] = v
                stage(parentDef, combine(parentDef.type, values))
                draw(d.name)
            end)
        end
        edit_value(d, value(m, d.name), function(v)
            stage(d, v)
        end)
    end
    map("<CR>", enter)
    local function step(delta)
        local d = current()
        if not d then
            return
        end
        if d.type == "int" or d.type == "double" then
            local v = tonumber(value(models[mode], d.name)) or 0
            return stage(d, tostring(v + delta))
        end
        if parts[d.type] and (not not expanded[d.name]) ~= (delta > 0) then
            return toggle()
        end
        if d.parent and delta < 0 then
            return toggle()
        end
        if d.type == "bool" then
            return enter()
        end
    end
    map("<Left>", function()
        step(-1)
    end)
    map("<Right>", function()
        step(1)
    end)
    map("<LeftMouse>", function()
        local pos = vim.fn.getmousepos()
        if pos.winid ~= w then
            return host.pick(pos)
        end
        if pos.winid == w and pos.line > 0 then
            api.nvim_win_set_cursor(w, { pos.line, 0 })
            enter()
        end
    end)
    map("<Space>", toggle)
    map("q", close)
    map("<Tab>", host.layout)
    map("<Esc>", function()
        if preview then
            preview = false
            draw()
        elseif query ~= "" then
            query = ""
            draw(true)
        else
            close()
        end
    end)
    map("/", function()
        if preview then
            return
        end
        vim.ui.input({ prompt = "属性名 / 类名 / 类型", default = query }, function(v)
            if v then
                query = v
                draw(true)
            end
        end)
    end)
    map("u", function()
        local d = current()
        if d and d.parent then
            d = d.parent
        end
        if d then
            changes[d.name] = nil
            draw(d.name)
        end
    end)
    map("r", function()
        local d = current()
        if d and d.parent then
            d = d.parent
        end
        if not d or not d.type then
            return
        end
        if models[mode].constructor and models[mode].constructor[d.name] then
            return warn("构造参数请在源码中重置")
        end
        stage(d, false)
    end)
    map("c", function()
        local d = current()
        if d and d.parent then
            d = d.parent
        end
        local alt = models[other()]
        if not d or not alt or not alt.values[d.name] then
            return warn("另一侧没有显式设置此属性")
        end
        if alt.locked[d.name] then
            return warn(alt.locked[d.name])
        end
        stage(d, alt.values[d.name])
    end)
    map("m", function()
        if not models[other()] or preview then
            return
        end
        if next(changes) then
            return warn("请先应用或撤回当前改动")
        end
        mode = other()
        draw()
    end)
    map("v", function()
        preview = not preview
        draw()
    end)
    map("s", function()
        if not next(changes) then
            return close()
        end
        local m = models[mode]
        local result, err = Model.plan(m, changes)
        if not result then
            return warn(err)
        end
        local ok, msg = save(m, result, changes)
        if ok then
            close()
        else
            warn(msg)
        end
    end)
    host.redraw = draw
    draw(true)
end
function M.existing(host, ctx, n, mode, after)
    local models = Model.targets(ctx, n)
    open(host, n.kind, n.name, models, mode, function(m, result)
        local path = ctx[m.mode]
        local ok, msg = Model.apply(path, m.source, result)
        if ok then
            vim.notify("已修改 " .. vim.fs.basename(path) .. " 缓冲区，保存后生效")
            if after then
                vim.schedule(after)
            end
        end
        return ok, msg
    end)
end
function M.draft(host, state)
    local defs = P.schema(state.kind)
    local values = vim.deepcopy(state.properties or {})
    local text = state.kind == "QGroupBox" and "title" or "text"
    if state.has_text and state.text ~= "" then
        values[text] = state.text
    end
    if state.tooltip and state.tooltip ~= "" then
        values.toolTip = state.tooltip
    end
    if state.enabled == false then
        values.enabled = "false"
    end
    if state.visible == false then
        values.visible = "false"
    end
    if tonumber(state.width) and tonumber(state.height) then
        local size = state.width .. "x" .. state.height
        if state.x then
            values.geometry = state.x .. "," .. state.y .. " " .. size
        elseif defs.minimumSize then
            values.minimumSize = size
        end
    end
    local function render(v)
        local lines, msg = P.generate(state.kind, v, state.mode == "cpp" and state.name or nil)
        if not lines then
            return nil, msg
        end
        return table.concat(lines, "\n")
    end
    local model = {
        draft = true,
        mode = state.mode,
        defs = defs,
        values = values,
        locked = {},
        source = render(values) or "",
    }
    function model:write(changes)
        local merged = vim.deepcopy(values)
        for k, v in pairs(changes) do
            merged[k] = v or nil
        end
        self.updated = merged
        return render(merged)
    end
    open(host, state.kind, state.name, { [state.mode] = model }, state.mode, function(m)
        local v = m.updated
        if v.geometry then
            if not state.x then
                return nil, "布局管理位置，请改用 minimumSize 或 maximumSize"
            end
            local x, y, w, h = P.encode(defs.geometry, v.geometry).cpp:match("^(%d+), (%d+), (%d+), (%d+)$")
            if not x then
                return nil, "插入位置需要非负坐标"
            end
            state.x, state.y, state.width, state.height = tonumber(x), tonumber(y), tonumber(w), tonumber(h)
            v.geometry = nil
        end
        if state.has_text then
            state.text = v[text] or ""
            v[text] = nil
        end
        state.tooltip = v.toolTip or ""
        v.toolTip = nil
        state.enabled = v.enabled ~= "false"
        v.enabled = nil
        state.visible = v.visible ~= "false"
        v.visible = nil
        if not state.x and values.minimumSize and not v.minimumSize then
            state.width, state.height = "", ""
        elseif v.minimumSize and not state.x then
            local w, h = P.encode(defs.minimumSize, v.minimumSize).cpp:match("QSize%((%d+), (%d+)%)")
            if tonumber(w) > 0 and tonumber(h) > 0 then
                state.width, state.height = tonumber(w), tonumber(h)
                v.minimumSize = nil
            else
                state.width, state.height = "", ""
            end
        end
        state.properties = v
        return true
    end)
end
return M
