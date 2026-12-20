-- One scratch window per reader. History holds views, not copies of Qt's large pages.
local M = {}
local api = vim.api
local ns = api.nvim_create_namespace("qt-assistant-doc-links")
local readers = {}

local function outline(toggle)
    local ok, panel = pcall(require, "outline")
    if not ok then
        if toggle then vim.notify("Qt助手: 未安装 outline.nvim", vim.log.levels.INFO) end
        return
    end
    local cfg_ok, ocfg = pcall(require, "outline.config")
    if cfg_ok and ocfg.o and next(ocfg.o) == nil then
        pcall(panel.setup, {})
    end
    local was_open = panel.is_open and panel.is_open()
    local changed = pcall(toggle and panel.toggle_outline or panel.open_outline, { focus_outline = false })
    if changed and panel.is_open and not was_open then return panel end
end

local function open_file(url)
    if type(url) ~= "string" or not url:match("^file:///") then return end
    local _, err = vim.ui.open(url)
    if err then vim.notify(tostring(err), vim.log.levels.WARN) end
end

local function split(source)
    local side = api.nvim_win_get_config(source).relative == "" and api.nvim_win_get_width(source) >= 160
    vim.cmd(side and "rightbelow vsplit" or "botright split")
    local win = api.nvim_get_current_win()
    local buf = api.nvim_create_buf(false, true)
    -- A second key during a long animated scroll would act on an intermediate
    -- line instead of the link or history position that was just selected.
    vim.b[buf].snacks_scroll = false
    vim.bo[buf].bufhidden = "wipe"
    vim.bo[buf].modifiable = false
    api.nvim_win_set_buf(win, buf)
    -- This is generated help. Avoid editor ftplugins that conceal C++ operators,
    -- install mappings twice or start formatters for an untitled Markdown file.
    vim.cmd("noautocmd setlocal filetype=markdown")
    if not pcall(vim.treesitter.start, buf, "markdown") then vim.bo[buf].syntax = "markdown" end
    if not side then api.nvim_win_set_height(win, math.max(1, math.floor(vim.o.lines * 0.65))) end
    local wo = vim.wo[win]
    wo.wrap, wo.linebreak, wo.breakindent = true, true, true
    wo.scrolloff, wo.showbreak = 0, ""
    wo.foldenable, wo.conceallevel = false, 0
    wo.signcolumn, wo.foldcolumn = "no", "0"
    wo.spell, wo.number, wo.relativenumber = false, false, false
    return win, buf
end

local function index_page(page)
    if page.sections then return end
    local anchors, properties = {}, {}
    for id, row in pairs(page.anchors) do anchors[row] = "#" .. id end
    page.sections, page.images = {}, {}
    local fence
    for row, line in ipairs(page.lines) do
        local ticks = line:match("^%s*(```+)")
        if fence then
            if ticks and #ticks >= #fence then fence = nil end
        elseif ticks then
            fence = ticks
        else
            local title = line:match("^#+%s+(.+)")
            if title then
                local item = { title = title, row = row, fragment = anchors[row] }
                table.insert(page.sections, item)
                if item.fragment and item.fragment:match("%-prop$") then properties[item.fragment] = item end
            end
        end
    end
    for _, link in ipairs(page.links) do
        if link[4]:match("^file:///") then
            table.insert(page.images, { row = link[1], col = link[2], url = link[4] })
        elseif properties[link[4]] then
            -- Qt documents accessors under the property, e.g. setVisible()
            -- has no heading of its own. Reuse links from the member summary.
            local item, text = properties[link[4]], page.lines[link[1]]
            if text:match("^%- ") and text:sub(link[3]+1,link[3]+1) == "(" then
                local alias = text:sub(link[2]+1,link[3]) .. "()"
                if not item.title:find(alias, 1, true) then item.title = item.title .. " · " .. alias end
            end
        end
    end
end

local function paint(buf, page, entry)
    index_page(page)
    local name = "qt-docs://" .. entry.name
    if api.nvim_buf_get_name(buf) ~= name then
        if vim.fn.bufexists(name) == 1 then name = name .. "?buf=" .. buf end
        api.nvim_buf_set_name(buf, name)
    end
    vim.bo[buf].modifiable = true
    api.nvim_buf_clear_namespace(buf, ns, 0, -1)
    api.nvim_buf_set_lines(buf, 0, -1, false, page.lines)
    vim.bo[buf].modifiable = false
    for _, link in ipairs(page.links) do
        api.nvim_buf_set_extmark(buf, ns, link[1] - 1, link[2], {
            end_col = link[3], hl_group = "Directory", priority = 110,
        })
    end
    local panel = package.loaded.outline
    if panel and panel.refresh_outline then pcall(panel.refresh_outline) end
end

local function bind(source, entry, initial, load)
    local win, buf = split(source)
    local owned_outline, page, previous
    local history, index, serial = {}, 0, 0
    local function valid()
        return api.nvim_win_is_valid(win) and api.nvim_win_get_buf(win) == buf
    end
    local function map(key, desc, fn)
        vim.keymap.set("n", key, fn, { buffer = buf, silent = true, desc = desc })
    end
    local function visit(item, position, result)
        serial = serial + 1
        local request = serial
        local function show(next_page)
            if request ~= serial or not valid() then return end
            api.nvim_win_call(win, function()
                local old = history[index]
                if old then old.view = vim.fn.winsaveview() end
                if not position then
                    position = index + 1
                    for i = #history, position, -1 do history[i] = nil end
                    history[position] = item
                end
                index = position
                if next_page ~= page then
                    -- Keep just the preceding document for immediate back/forward.
                    if old then previous = { path = old.entry.path, page = page } end
                    page = next_page
                    paint(buf, page, item.entry)
                end
                if item.view then
                    vim.fn.winrestview(item.view)
                else
                    api.nvim_win_set_cursor(win, { item.line or page.line or 1, 0 })
                    vim.cmd("normal! zt")
                end
            end)
        end
        if result then
            show(result)
        elseif item.entry.path == history[index].entry.path then
            show(page)
        elseif previous and previous.path == item.entry.path then
            show(previous.page)
        else
            load(item.entry, show)
        end
    end

    local function move_link(forward)
        local row, col = unpack(api.nvim_win_get_cursor(win))
        local links = page.links
        for i = forward and 1 or #links, forward and #links or 1, forward and 1 or -1 do
            local r, a, b = unpack(links[i])
            if (forward and (r > row or (r == row and a > col)))
                or (not forward and (r < row or (r == row and b <= col))) then
                api.nvim_win_set_cursor(win, { r, a })
                return
            end
        end
    end
    local function follow()
        local row, col = unpack(api.nvim_win_get_cursor(win))
        local link, count = nil, 0
        for _, candidate in ipairs(page.links) do
            if candidate[1] > row then break end
            if candidate[1] == row then
                if col >= candidate[2] and col < candidate[3] then link = candidate; break end
                count = count + 1
                link = count == 1 and candidate or nil
            end
        end
        if not link then
            vim.notify("Qt助手: 用 ]l 和 [l 移到文档链接", vim.log.levels.INFO)
            return
        end
        local dest = link[4]
        if dest:match("^file:///") then return open_file(dest) end
        if dest:sub(1, 1) == "#" then
            local line = page.anchors[dest:sub(2)]
            if line then return visit({ entry = history[index].entry, line = line, fragment = dest }) end
            dest = page.path .. dest
        end
        local title = dest:match("([^/]+)%.html?") or "Qt"
        visit({ entry = { name = title, path = dest } })
    end
    map("<CR>", "打开 Qt 文档链接或插图", follow)
    local function section(direction)
        local row = api.nvim_win_get_cursor(win)[1]
        local list = page.sections
        for i = direction == 1 and 1 or #list, direction == 1 and #list or 1, direction do
            if (list[i].row - row) * direction > 0 then
                api.nvim_win_set_cursor(win, { list[i].row, 0 })
                return
            end
        end
    end
    map("]]", "下一节", function() section(1) end)
    map("[[", "上一节", function() section(-1) end)
    map("gs", "查找本页成员和章节", function()
        local current = page
        if #current.sections == 0 then
            vim.notify("Qt助手: 本页没有章节标题", vim.log.levels.INFO)
            return
        end
        vim.ui.select(current.sections, {
            prompt = "Qt 本页成员和章节",
            format_item = function(item) return item.title end,
        }, function(item)
            if item and valid() and page == current then
                visit({ entry = history[index].entry, line = item.row, fragment = item.fragment })
            end
        end)
    end)
    map("gi", "预览本页插图", function()
        local row, col = unpack(api.nvim_win_get_cursor(win))
        local first = 1
        for i, image in ipairs(page.images) do
            if image.row == row and image.col <= col then
                first = i
            elseif image.row >= row then
                if page.images[first].row ~= row then first = i end
                break
            end
        end
        require("qt-assistant.core.doc_image").open(page.images, first, open_file)
    end)
    map("]l", "下一个 Qt 文档链接", function() move_link(true) end)
    map("[l", "上一个 Qt 文档链接", function() move_link(false) end)
    map("<C-o>", "返回上一处", function()
        if index > 1 then visit(history[index - 1], index - 1) end
    end)
    map("<C-i>", "前进到下一处", function()
        if index < #history then visit(history[index + 1], index + 1) end
    end)
    map("gx", "打开本地 Qt 原文和插图", function()
        local fragment = history[index].fragment
        local url = page.url
        if fragment and type(url) == "string" then
            url = url:gsub("#.*$", "") .. "#" .. vim.uri_encode(fragment:sub(2))
        end
        open_file(url)
    end)
    map("gO", "切换 Qt 文档大纲", function() owned_outline = outline(true) end)
    map("q", "关闭文档", function()
        if owned_outline and owned_outline.is_open() then owned_outline.close_outline() end
        if valid() then api.nvim_win_close(win, false) end
        if api.nvim_win_is_valid(source) then api.nvim_set_current_win(source) end
    end)
    visit({ entry = entry }, nil, initial)
    readers[buf] = function(next_entry) visit({ entry = next_entry }) end
    api.nvim_create_autocmd("BufWipeout", { buffer = buf, once = true, callback = function()
        readers[buf] = nil
    end })
    if api.nvim_win_get_width(win) >= 116 then
        vim.schedule(function()
            if valid() and api.nvim_get_current_win() == win then owned_outline = outline(false) end
        end)
    end
end

function M.open(entry, load)
    local source = api.nvim_get_current_win()
    local current = readers[api.nvim_get_current_buf()]
    if current then return current(entry) end
    load(entry, function(page)
        if not api.nvim_win_is_valid(source) or api.nvim_get_current_win() ~= source then return end
        bind(source, entry, page, load)
    end)
end

return M
