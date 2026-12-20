local L = require("qt-assistant.core.widget_layout")
local widgets = require("qt-assistant.core.widgets")
local api = vim.api
local lines = {
    '<ui version="4.0">',
    "<class>MainWindow</class>",
    '<widget class="QMainWindow" name="MainWindow">',
    ' <widget class="QMenuBar" name="menuBar"/>',
    ' <widget class="QWidget" name="centralWidget">',
    '  <layout class="QVBoxLayout" name="mainLayout">',
}
for i = 1, 4 do
    lines[#lines + 1] = ('   <item><layout class="QGridLayout" name="grid%d">'):format(i)
    for j = 1, 60 do
        lines[#lines + 1] = ('    <item row="%d" column="%d"><widget class="QLabel" name="label%d_%d"/></item>'):format(
            math.floor((j - 1) / 4),
            (j - 1) % 4,
            i,
            j
        )
    end
    lines[#lines + 1] = "   </layout></item>"
end
vim.list_extend(lines, {
    "  </layout>",
    " </widget>",
    ' <widget class="QToolBar" name="tools">',
    '  <addaction name="openFile"/>',
    " </widget>",
    ' <widget class="QStatusBar" name="status"/>',
    ' <action name="openFile"><property name="text"><string>打开</string></property></action>',
    "</widget>",
    "</ui>",
})
local xml = table.concat(lines, "\n")
local source = [[MainWindow::MainWindow(QWidget *parent) : QMainWindow(parent)
{
    ui->setupUi(this);
}]]
local tree = L.scan({ xml = xml, source = source })
local outline = require("qt-assistant.core.widget_structure").new(tree)
local nodes = {}
for _, n in ipairs(tree) do
    nodes[n.name] = n
end
assert(not nodes.MainWindow.props.text and nodes.openFile.parent == nodes.tools)
assert(nodes.openFile.props.text == "打开" and nodes.openFile.kind == "QAction")
local compact = outline:rows(true, {})
local icons = require("qt-assistant.core.widget_icons")
local saved = vim.g.qt_assistant_icons
vim.g.qt_assistant_icons = true
local grid_icon = icons.get("QGridLayout")
local button_icon = icons.get("QPushButton")
assert(grid_icon ~= button_icon and vim.fn.strdisplaywidth(grid_icon) == 1)
vim.g.qt_assistant_icons = false
assert(icons.get("QGridLayout") == "网")
vim.g.qt_assistant_icons = saved
assert(#compact == 8, "only the eight structural parents should remain, got " .. #compact)
assert(#outline:rows(true, { [nodes.grid1] = true }) == 68)
assert(#outline:rows(false, {}) == #tree)
for _, mode in ipairs({ "ui", "cpp" }) do
    local choices, target = outline:targets(mode, "QPushButton")
    assert(#choices == 8 and target[nodes.MainWindow] == nodes.mainLayout)
    assert(target[nodes.centralWidget] == nodes.mainLayout and target[nodes.grid4] == nodes.grid4)
    assert(target[nodes.tools] == nodes.tools)
    local _, layoutTargets = outline:targets(mode, "QVBoxLayout")
    assert(not layoutTargets[nodes.tools])
    local bars, barTargets = outline:targets(mode, "QToolBar")
    assert(#bars == 1 and barTargets[nodes.MainWindow] == nodes.MainWindow)
end

local function render(parent, kind, mode)
    local state = {
        mode = mode,
        parent = parent,
        kind = kind,
        name = "added",
        text = kind == "QPushButton" and "搜索" or "",
    }
    local plan = assert(widgets.plan({ xml = xml, source = source }, state))
    local new = vim.split(mode == "ui" and xml or source, "\n")
    for i = plan.stop, plan.start, -1 do
        table.remove(new, i)
    end
    for i = #plan.lines, 1, -1 do
        table.insert(new, plan.start, plan.lines[i])
    end
    return table.concat(new, "\n")
end
local toolbar = render(nodes.tools, "QPushButton", "ui")
local toolbarCpp = render(nodes.tools, "QPushButton", "cpp")
assert(toolbarCpp:find("ui->tools->addWidget(added);", 1, true))
local newbar = render(nodes.MainWindow, "QToolBar", "ui")
assert(render(nodes.MainWindow, "QToolBar", "cpp"):find("this->addToolBar(added);", 1, true))
local native = L.scan({
    source = [[
    auto *window = new QMainWindow();
    auto *center = new QWidget();
    window->setCentralWidget(center);
    auto *box = new QVBoxLayout(center);
    auto *bar = new QToolBar();
    window->addToolBar(Qt::TopToolBarArea, bar);
]],
})
local structure = require("qt-assistant.core.widget_structure").new(native)
local _, targets = structure:targets("cpp", "QLineEdit")
assert(targets[native[1]].name == "box" and native[4].parent == native[1])
local class = L.scan({
    source = [[
    auto *center = new QWidget(this);
    setCentralWidget(center);
    auto *layout = new QHBoxLayout(center);
    auto *tools = addToolBar(tr("编辑"));
    auto *filter = new QLineEdit(tools);
    tools->addWidget(filter);
]],
})
local _, classTargets = require("qt-assistant.core.widget_structure").new(class):targets("cpp", "QLabel")
assert(class[1].kind == "QMainWindow" and classTargets[class[1]].name == "layout")
assert(class[4].kind == "QToolBar" and class[5].parent == class[4])
local empty = '<ui version="4.0"><class>Simple</class><widget name="Simple" class="QMainWindow"/></ui>'
local root = L.ui(empty)[1]
local plan =
    assert(widgets.plan({ xml = empty }, { kind = "QPushButton", mode = "ui", name = "create", parent = root }))
local with_center = table.concat(plan.lines, "\n")
local result = L.ui(with_center)
assert(result[2].kind == "QWidget" and result[3].kind == "QVBoxLayout" and result[4].parent == result[3])
if vim.env.QT_LAYOUT_FIXTURE then
    for key, value in pairs({ large = xml, toolbar = toolbar, newbar = newbar, with_center = with_center }) do
        vim.fn.writefile(vim.split(value, "\n"), vim.env.QT_LAYOUT_FIXTURE .. "/" .. key .. ".ui")
    end
    vim.fn.writefile(vim.split(toolbarCpp, "\n"), vim.env.QT_LAYOUT_FIXTURE .. "/toolbar.cpp")
    vim.fn.writefile(vim.split(source, "\n"), vim.env.QT_LAYOUT_FIXTURE .. "/large.cpp")
end

local file = vim.fn.tempname() .. ".ui"
vim.fn.writefile(lines, file)
vim.cmd("tabedit " .. vim.fn.fnameescape(file))
local buf = api.nvim_get_current_buf()
local function key(keys)
    api.nvim_feedkeys(api.nvim_replace_termcodes(keys, true, false, true), "mx", false)
end
local function screen()
    local out = {}
    for _, win in ipairs(api.nvim_list_wins()) do
        local b = api.nvim_win_get_buf(win)
        if vim.bo[b].filetype == "qt_widget_panel" then
            vim.list_extend(out, api.nvim_buf_get_lines(b, 0, -1, false))
        end
    end
    return table.concat(out, "\n")
end
local ok, err = pcall(function()
    widgets.insert(file)
    assert(screen():find("父级总览"), screen())
    local function right_panel()
        for _, win in ipairs(api.nvim_list_wins()) do
            local b = api.nvim_win_get_buf(win)
            if vim.bo[b].filetype == "qt_widget_panel" then
                local text = table.concat(api.nvim_buf_get_lines(b, 0, -1, false), "\n")
                if text:find("父级总览") or text:find("全部控件") then
                    return text
                end
            end
        end
        error("no structure tree")
    end
    local right = right_panel()
    assert(right:find(icons.get("QGridLayout"), 1, true) and right:find(icons.get("QPushButton"), 1, true), right)
    assert(not right:find("QGridLayout") and not right:find("ui:") and not right:find("QPushButton"), right)
    assert(right:find("mainLayout") and right:find("grid1"))
    key("<Tab>")
    assert(screen():find("QVBoxLayout") and screen():find(".ui:6", 1, true) and screen():find("中心布局"), screen())
    key("<Tab>")
    key("<Tab>gg<CR>v")
    assert(screen():find("pushButton") and screen():find("mainLayout"), screen())
    key("v")
    key("<Tab>j<Space>j")
    assert(screen():find("label1_1"), screen())
    assert(screen():find("QLabel") and not right_panel():find("QLabel"))
    assert(screen():find("行 0") and screen():find("列 0"))
    key("o")
    assert(screen():find("全部控件"), screen())
    key("oG<CR>")
    assert(screen():find("tools") and not screen():find("横坐标"), screen())
    key("s")
    local result = L.ui(table.concat(api.nvim_buf_get_lines(buf, 0, -1, false), "\n"))
    for _, n in ipairs(result) do
        if n.name == "pushButton" then
            assert(n.parent.name == "tools")
            return
        end
    end
    error("toolbar child missing")
end)
vim.cmd("tabclose!")
api.nvim_buf_delete(buf, { force = true })
vim.fn.delete(file)
assert(ok, err)
print("Large Qt overview and toolbar targets passed")
