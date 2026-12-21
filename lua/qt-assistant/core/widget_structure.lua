-- Structural parents and actual insertion targets are distinct in Qt.
-- A main window owns a central widget, which can already own a layout.
local gen = require("qt-assistant.core.widget_insert")
local M = {}
M.__index = M
local containers = {
    QWidget = true,
    QDialog = true,
    QGroupBox = true,
    QFrame = true,
    QSplitter = true,
    QMainWindow = true,
    QToolBar = true,
}
local chrome = {
    QMenuBar = true,
    QMenu = true,
    QStatusBar = true,
    QDockWidget = true,
    QToolBar = true,
}

-- Keep one editable source target even when a loop creates many instances.
function M.content(n)
    local p = n.preview_props or n.props or {}
    local text = p.text or p.title or p.windowTitle or p.placeholderText
    if n.preview_text then
        text = p.text
    elseif n.labels then
        text = table.concat(n.labels, " / ")
    elseif n.dynamic_text then
        text = (n.initial_text and (n.initial_text .. "  ") or "") .. "[动态文本]"
    elseif n.element == "cpp" and (p.icon or p.pixmap) and not text then
        text = "[动态图片]"
    end
    return text and tostring(text):gsub("[%c]", " ") or ""
end

function M:label(n)
    local name = n.display_name or n.name or n.kind
    if n.alias then name = n.alias .. " (" .. name .. ")" end
    local text = M.content(n)
    if self.instances[n] then
        local parts = {}
        local source = self.instances[n]
        for i, title in ipairs(source.labels) do
            parts[i] = ("[%d] %s"):format(source.label_start + (i-1)*source.label_step, title)
        end
        text = table.concat(parts, "   ")
    end
    if n.base_kind and n.base_kind ~= n.kind then
        name = name .. " (" .. n.kind .. " → " .. n.base_kind .. ")"
    end
    if n.alias and n.kind == n.base_kind then name = name .. " · " .. n.kind end
    if n.factory then
        name = name .. " ← " .. n.factory .. "()"
        if n.origin then name = name .. " · " .. vim.fs.basename(n.origin) .. ":" .. n.origin_line end
    end
    if n.repetitions then name = name .. " × " .. n.repetitions end
    if n.preview_props then
        name = name .. " [预览]"
        if n.preview_props.visible == "false" then name = name .. " [隐藏]" end
        if n.preview_props.enabled == "false" then name = name .. " [禁用]" end
    end
    if n.dynamic_index then text = text .. "  [动态位置]" end
    return name .. (text ~= "" and "  ·  " .. text or "")
end

function M.new(tree)
    local self =
        setmetatable({ tree = tree, main = {}, layout = {}, index = {}, roles = {}, leaf = {}, groups = {} }, M)
    self.instances = {}
    for i, n in ipairs(tree) do
        if n.labels and n.parent and gen.box(n.parent.kind) then
            local host = n.parent.parent
            if host and host.kind == "QWidget" then self.instances[host] = n end
        end
        self.index[n] = i
        local p = n.parent
        if p then
            if gen.box(n.kind) and not gen.box(p.kind) then
                self.layout[p] = n
            end
            if p.kind == "QMainWindow" and (n.central or (n.element == "widget" and not chrome[n.kind])) then
                self.main[p] = n
            end
        end
    end
    for _, n in ipairs(tree) do
        local p = n.parent
        if n.kind == "QMainWindow" then
            self.roles[n] = "主窗口"
        elseif n.kind == "QToolBar" then
            self.roles[n] = "工具栏"
        elseif p and self.main[p] == n then
            self.roles[n] = "中心控件"
        elseif gen.box(n.kind) then
            self.roles[n] = p and p.parent and self.main[p.parent] == p and "中心布局"
                or p and gen.box(p.kind) and "子布局"
                or "布局"
        elseif containers[n.kind] or containers[n.base_kind] or self.layout[n] then
            self.roles[n] = "容器"
        end
        if self.roles[n] then
            local ancestor = n
            while ancestor and not self.groups[ancestor] do
                self.groups[ancestor] = true
                ancestor = ancestor.parent
            end
        end
    end
    for _, n in ipairs(tree) do
        if n.parent and not self.groups[n] then
            self.leaf[n.parent] = (self.leaf[n.parent] or 0) + 1
        end
    end
    return self
end

-- Rows refer to the original tree, including after a branch is expanded.
function M:rows(compact, expanded)
    local out = {}
    for i, n in ipairs(self.tree) do
        if not compact or self.groups[n] or expanded[n.parent] then
            out[#out + 1] = i
        end
    end
    return out
end

function M:targets(mode, kind)
    local choices, dest = {}, {}
    for _, n in ipairs(self.tree) do
        local target
        if kind == "QToolBar" then
            if n.kind == "QMainWindow" then
                target = n
            end
        elseif n.kind == "QToolBar" or n.kind == "QSplitter" then
            if not gen.box(kind) then
                target = n
            end
        elseif n.kind == "QMainWindow" and not self.main[n] then
            -- An arbitrary C++ constructor can already install a central
            -- widget outside the visible function. Never replace it blindly.
            if mode == "ui" then
                target = n
            end
        elseif self.roles[n] then
            local content = self.main[n] or n
            target = self.layout[content] or content
        end
        if
            target and not target.instance and not n.instance
            and (
                (mode == "ui" and target.element ~= "cpp" and target.close_col)
                or (mode == "cpp" and target.cpp_expr and target.insert_line)
            )
        then
            choices[#choices + 1] = n
            dest[n] = target
        end
    end
    return choices, dest
end

return M
