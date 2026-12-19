local M = {}
local api = vim.api
local log = { qDebug = true, qInfo = true, qWarning = true, qCritical = true, qFatal = true, qNoDebug = true }
local cache = {}

-- Resolve public forwarding headers against the active kit, never a project-wide scan.
local function resolve(symbol)
    local name = log[symbol] and "QDebug" or symbol
    local cfg = require("qt-assistant.core.config").get()
    local roots = (cfg.qt_discovery or {}).roots or {}
    local prefix = roots[1] or vim.env.QTDIR
    if not prefix or prefix == "" then
        return name == "QDebug" and { name = name, module = "QtCore" }
    end
    local key = prefix .. "/" .. name
    if cache[key] ~= nil then
        return cache[key]
    end
    local base = prefix .. "/include/"
    for _, mod in ipairs({
        "QtCore",
        "QtGui",
        "QtWidgets",
        "QtNetwork",
        "QtSql",
        "QtConcurrent",
        "QtQml",
        "QtQuick",
        "QtPrintSupport",
        "QtMultimedia",
        "QtSvg",
        "QtOpenGL",
        "QtUiTools",
        "QtTest",
        "QtSerialPort",
        "QtXml",
    }) do
        local path = base .. mod .. "/" .. name
        if vim.fn.filereadable(path) == 1 then
            local first = vim.fn.readfile(path, "", 1)[1] or ""
            cache[key] = { name = name, module = mod, alias = first:match('#%s*include%s*[<"]([^>"]+)') }
            break
        end
    end
    cache[key] = cache[key] or (name == "QDebug" and { name = name, module = "QtCore" }) or false
    return cache[key]
end

-- Strip comments and literals while retaining the line numbers of the edited text.
local function code(line, state)
    local out, i = {}, 1
    while i <= #line do
        if state then
            local _, last = line:find(state, i, true)
            if not last then
                break
            end
            i, state = last + 1, nil
        else
            local at = line:find("[/\"']", i)
            if not at then
                table.insert(out, line:sub(i))
                break
            end
            table.insert(out, line:sub(i, at - 1))
            local pair = line:sub(at, at + 1)
            local c = line:sub(at, at)
            if pair == "//" then
                break
            elseif pair == "/*" then
                state = "*/"
                i = at + 2
            elseif c == "/" then
                i = at + 1
            else
                local delim = line:sub(at - 1, at - 1) == "R" and line:match('^"([^%s()\\]*)%(', at)
                if delim then
                    state = ")" .. delim .. '"'
                    i = at + 2 + #delim
                else
                    i = at + 1
                    while i <= #line do
                        local ch = line:sub(i, i)
                        if ch == c then
                            i = i + 1
                            break
                        end
                        i = i + (ch == "\\" and 2 or 1)
                    end
                end
            end
            table.insert(out, " ")
        end
    end
    return table.concat(out), state
end

local function candidate(word)
    return log[word] or word:match("^Q[A-Z]%w+$")
end

function M.plan(lines, first, last, original)
    local seen, wanted, added = {}, {}, {}
    local state, guard, depth, anchor, preamble = nil, nil, 0, 0, true
    for i, line in ipairs(lines) do
        local text
        text, state = code(line, state)
        local directive = text:match("^%s*#%s*(%w+)")
        if directive == "include" then
            local path = line:match('^%s*#%s*include%s*[<"]([^>"]+)')
            if path then
                local leaf = path:match("[^/]+$")
                seen[leaf] = true
                if depth == 0 and preamble then
                    anchor = i
                end
            end
        elseif directive == "ifndef" and preamble and depth == 0 and not guard then
            guard = text:match("#%s*ifndef%s+(%w+)")
            depth = 1
        elseif directive == "define" and guard and depth == 1 and text:match("#%s*define%s+(%w+)") == guard then
            depth = 0
            anchor = i
        elseif directive and directive:match("^if") then
            depth = depth + 1
        elseif directive == "endif" then
            depth = math.max(0, depth - 1)
        elseif directive == "pragma" and text:find("once") and preamble then
            anchor = i
        elseif not directive and text:find("%S") then
            preamble = false
            if i >= first and i <= last then
                for pos, word in text:gmatch("()([%w_]+)") do
                    local before = text:sub(1, pos - 1)
                    if
                        candidate(word)
                        and not before:match("[%.:]%s*$")
                        and not before:match("%->%s*$")
                        and not before:match("class%s+$")
                        and not before:match("struct%s+$")
                        and not (original or ""):match("%f[%w_]" .. word .. "%f[^%w_]")
                    then
                        wanted[word] = true
                    end
                end
            end
        elseif preamble and not directive and depth == 0 and not state and anchor == i - 1 then
            anchor = i
        end
    end
    for word in pairs(wanted) do
        local h = resolve(word)
        if
            h
            and not seen[h.name]
            and not seen[h.module]
            and not seen[(h.alias or ""):match("[^/]+$") or ""]
            and not (h.name == "QDebug" and seen["qdebug.h"])
        then
            seen[h.name] = true
            table.insert(added, "#include <" .. h.name .. ">")
        end
    end
    table.sort(added)
    return anchor, added
end

local function enabled(b)
    local bo = vim.bo[b]
    return vim.g.qt_auto_include ~= false
        and vim.b[b].qt_auto_include ~= false
        and bo.filetype == "cpp"
        and bo.buftype == ""
        and bo.modifiable
        and not bo.readonly
end

function M.setup()
    local group = api.nvim_create_augroup("QtAssistantAutoInclude", { clear = true })
    local sessions = {}
    api.nvim_create_autocmd("InsertEnter", {
        group = group,
        callback = function(e)
            if enabled(e.buf) then
                sessions[e.buf] =
                    { row = vim.fn.line("."), line = api.nvim_get_current_line(), tick = api.nvim_buf_get_changedtick(
                        e.buf
                    ) }
            end
        end,
    })
    api.nvim_create_autocmd({ "InsertLeave", "BufWritePre", "BufWipeout" }, {
        group = group,
        callback = function(e)
            local b = e.buf
            local s = sessions[b]
            sessions[b] = nil
            if not s or e.event == "BufWipeout" or b ~= api.nvim_get_current_buf() or not enabled(b) then
                return
            end
            if s.tick ~= api.nvim_buf_get_changedtick(b) then
                local first, last = math.min(s.row, vim.fn.line(".")), math.max(s.row, vim.fn.line("."))
                local changed = api.nvim_buf_get_lines(b, first - 1, last, false)
                if table.concat(changed, "\n"):find("[qQ]%u") then
                    local anchor, added = M.plan(api.nvim_buf_get_lines(b, 0, -1, false), first, last, s.line)
                    if added and #added > 0 then
                        pcall(vim.cmd, "undojoin")
                        api.nvim_buf_set_lines(b, anchor, anchor, false, added)
                    end
                end
            end
            if e.event == "BufWritePre" and vim.fn.mode() == "i" then
                sessions[b] = {
                    row = vim.fn.line("."),
                    line = api.nvim_get_current_line(),
                    tick = api.nvim_buf_get_changedtick(b),
                }
            end
        end,
    })
end

return M
