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

function M.new(tree)
    local self =
        setmetatable({ tree = tree, main = {}, layout = {}, index = {}, roles = {}, leaf = {}, groups = {} }, M)
    for i, n in ipairs(tree) do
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
        elseif containers[n.kind] or self.layout[n] then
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
            target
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
