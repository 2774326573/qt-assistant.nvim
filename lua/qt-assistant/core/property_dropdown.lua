-- A property dropdown occupies lines in the existing property buffer.
-- Keep focus on the property while the highlighted option moves.
local M = {}
local ns = vim.api.nvim_create_namespace("qt_inline_choices")
local api = vim.api
local moves = {
    j = 1,
    k = -1,
    ["<Up>"] = -1,
    ["<Down>"] = 1,
    ["<ScrollWheelUp>"] = -1,
    ["<ScrollWheelDown>"] = 1,
    ["<PageUp>"] = -1,
    ["<PageDown>"] = 1,
    ["<Home>"] = -1,
    ["<End>"] = 1,
}

function M.open(win, field, old, finish)
    local buf = api.nvim_win_get_buf(win)
    local items, multi = field.enum, field.flags
    local choices = {}
    for s in (old or ""):gmatch("[^|]+") do
        choices[vim.trim(s)] = true
    end
    local index, first, count = 1, 1, 0
    for i, item in ipairs(items) do
        if choices[item] then
            index = i
            break
        end
    end

    local menu = {
        name = field.name,
        hint = multi and "  ↑↓ 选择  空格勾选  ↵ 确定  Esc 收起"
            or "  ↑↓ 选择  ↵ 确定  Esc 收起",
    }
    local anchor, start, page
    local function render()
        local width = api.nvim_win_get_width(win)
        local height = api.nvim_win_get_height(win)
        local label = api.nvim_buf_get_lines(buf, anchor - 1, anchor, false)[1]
        local prefix = label:match("^(.-)│") or ""
        local offset = math.min(vim.fn.strdisplaywidth(prefix), math.max(0, width - 14))
        local gutter = string.rep(" ", offset) .. "│"
        start = offset + 1
        page = math.min(#items, math.max(1, math.min(8, height - 4)))
        first = math.min(math.max(first, index - page + 1), index, #items - page + 1)
        local lines = {}
        local function option(text)
            local room = width - start
            local size = vim.fn.strdisplaywidth(text)
            if size > room then
                while vim.fn.strdisplaywidth(text) > room - 1 do
                    text = vim.fn.strcharpart(text, 0, vim.fn.strchars(text) - 1)
                end
                text = text .. "…"
                size = vim.fn.strdisplaywidth(text)
            end
            lines[#lines + 1] = gutter .. text .. string.rep(" ", math.max(0, room - size))
        end
        for i = first, first + page - 1 do
            local item = items[i]
            local marker = multi and (choices[item] and " ☑ " or " ☐ ") or (choices[item] and " ✓ " or "   ")
            if i == first and first > 1 then
                marker = "↑" .. marker:sub(2)
            elseif i == first + page - 1 and i < #items then
                marker = "↓" .. marker:sub(2)
            end
            option(marker .. item:gsub("^.-::", ""))
        end
        if multi then
            option(vim.tbl_contains(choices, true) and " ✓ 确定" or " 请选择一项")
        end
        vim.bo[buf].modifiable = true
        api.nvim_buf_clear_namespace(buf, ns, 0, -1)
        api.nvim_buf_set_lines(buf, anchor, anchor + count, false, lines)
        count = #lines
        vim.bo[buf].modifiable = false
        for i, line in ipairs(lines) do
            local group = i > page and "PmenuExtra" or (first + i - 1 == index and "PmenuSel" or "Pmenu")
            api.nvim_buf_set_extmark(
                buf,
                ns,
                anchor + i - 1,
                #gutter,
                { end_col = #line, hl_group = group, priority = 150 }
            )
        end
        -- Scroll only when needed, including when a wrapped value or
        -- another property above the selection consumes extra screen rows.
        api.nvim_win_call(win, function()
            local top = vim.fn.line("w0")
            local function rows()
                return api.nvim_win_text_height(win, { start_row = top - 1, end_row = anchor + count - 1 }).all
            end
            while top < anchor and rows() > height do
                top = top + 1
            end
            if top ~= vim.fn.line("w0") then
                vim.fn.winrestview({ topline = top })
            end
        end)
    end

    function menu.attach()
        anchor = api.nvim_win_get_cursor(win)[1]
        count = 0
        render()
    end
    local function close(value)
        for key in pairs(moves) do
            vim.keymap.del("n", key, { buffer = buf })
        end
        api.nvim_buf_clear_namespace(buf, ns, 0, -1)
        finish(value)
    end
    local function confirm()
        if not multi then
            return close(items[index])
        end
        local selected = vim.tbl_filter(function(item)
            return choices[item]
        end, items)
        if #selected == 0 then
            return
        end
        close(table.concat(selected, "|"))
    end
    local function toggle()
        if not multi then
            return confirm()
        end
        local key = items[index]
        choices[key] = not choices[key]
        render()
    end

    function menu.key(key)
        if key == "<CR>" then
            return confirm()
        end
        if key == "<Space>" then
            return toggle()
        end
        if key == "<LeftMouse>" then
            local pos = vim.fn.getmousepos()
            local row = pos.line - anchor
            if pos.winid == win and row > 0 and row <= count and pos.wincol > start then
                if row > page then
                    return confirm()
                end
                index = first + row - 1
                return toggle()
            end
        end
        close()
    end
    for key, delta in pairs(moves) do
        vim.keymap.set("n", key, function()
            local step = delta
            if key == "<Home>" or key == "<End>" then
                step = delta * #items
            elseif key == "<PageUp>" or key == "<PageDown>" then
                step = delta * page
                first = math.max(1, first + step)
            end
            index = math.min(#items, math.max(1, index + step))
            render()
        end, { buffer = buf, nowait = true, silent = true })
    end
    return menu
end
return M
