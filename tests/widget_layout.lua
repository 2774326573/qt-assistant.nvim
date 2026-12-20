local L = require("qt-assistant.core.widget_layout")
local widgets = require("qt-assistant.core.widgets")
local xml = [[<ui version="4.0">
<class>Panel</class>
<!-- a comment
     on two lines -->
<widget class="QWidget" name="Panel">
 <layout class="QGridLayout" name="grid">
  <item column="0" row="0" colspan="2"><widget class="QLabel" name="label">
   <property name="text"><string>姓名 &amp; ID</string></property>
   <property name="minimumSize"><size><width>80</width>
    <height>24</height></size></property>
  </widget></item>
  <item row="1" column="0"><widget class="QLineEdit" name="edit"/></item>
  <item row="2" column="0"><layout class="QHBoxLayout" name="buttons"/></item>
 </layout>
</widget>
</ui>]]
local cpp = [[Panel::Panel(QWidget *parent) : QWidget(parent)
{
    ui->setupUi(this);
    ui->label->setText(tr("代码标题"));
    auto *cancel = new QPushButton(tr("取消"), this);
    cancel->setEnabled(false);
    ui->buttons->addWidget(cancel);
    // auto *ignored = new QLabel(this);
    auto *localGrid = new QGridLayout();
    auto *info = new QLabel(this);
    info->setGeometry(10, 20, 90, 32);
    localGrid->addWidget(info,
                         1, 2, 2, 3);
}]]
local ctx = { xml = xml, source = cpp }
local tree = L.scan(ctx)
local nodes = {}
for _, it in ipairs(tree) do
    nodes[it.name] = it
end
assert(nodes.Panel.start_line == 5 and not nodes.Panel.props.text)
assert(nodes.label.parent == nodes.grid and nodes.label.props.minimumSize == "80x24")
assert(nodes.label.props.text == "代码标题" and nodes.label.row == 0 and nodes.label.colspan == 2)
assert(nodes.edit.parent == nodes.grid and nodes.buttons.parent == nodes.grid)
assert(nodes.cancel.parent == nodes.buttons and nodes.cancel.props.enabled == "false")
assert(nodes.cancel.props.text == "取消" and nodes.buttons.cpp_expr == "ui->buttons")
assert(nodes.info.parent == nodes.localGrid and nodes.info.row == 1 and nodes.info.column == 2)
assert(nodes.info.props.geometry == "10,20 90x32" and not nodes.ignored)
assert(L.conflict(tree, nodes.localGrid, 2, 4) == nodes.info)
assert(L.conflict(tree, nodes.grid, 0, 1) == nodes.label)
assert(not L.conflict(tree, nodes.grid, 1, 1))
local state = {
    kind = "QPushButton",
    name = "save",
    text = "保存 & <OK>",
    grid_row = 1,
    grid_col = 1,
    enabled = false,
    visible = false,
    width = "92",
    height = "30",
    mode = "ui",
    parent = nodes.grid,
}
local function apply(original, spec)
    local lines = vim.split(original, "\n", { plain = true })
    for i = spec.stop, spec.start, -1 do
        table.remove(lines, i)
    end
    for i = #spec.lines, 1, -1 do
        table.insert(lines, spec.start, spec.lines[i])
    end
    return table.concat(lines, "\n")
end
local changed = apply(xml, widgets.plan(ctx, state))
assert(changed:find('row="1" column="1"', 1, true))
assert(changed:find("保存 &amp; &lt;OK&gt;", 1, true))
assert(changed:find("<bool>false</bool>", 1, true))
state.parent = nodes.buttons
local nested = apply(xml, widgets.plan(ctx, state))
assert(nested:find('name="buttons">%s*<item>%s*<widget class="QPushButton"'))
assert(nested:find("</item>%s*</layout></item>"))
state.mode = "cpp"
local with_code = apply(cpp, widgets.plan(ctx, state))
assert(with_code:find("ui->setupUi(this);", 1, true) and with_code:find("ui->buttons->addWidget(save);", 1, true))
assert(with_code:find("addWidget(cancel)", 1, true) < with_code:find("addWidget(save)", 1, true))
state.parent = nodes.localGrid
with_code = apply(cpp, widgets.plan(ctx, state))
assert(with_code:find("localGrid->addWidget(save, 1, 1);", 1, true))
assert(with_code:find("1, 2, 2, 3);", 1, true) < with_code:find("addWidget(save", 1, true))
if vim.env.QT_LAYOUT_FIXTURE then
    vim.fn.writefile(vim.split(changed, "\n"), vim.env.QT_LAYOUT_FIXTURE .. "/grid.ui")
    vim.fn.writefile(vim.split(nested, "\n"), vim.env.QT_LAYOUT_FIXTURE .. "/nested.ui")
end
local panel = require("qt-assistant.core.widget_panel")
state.builtins = { QPushButton = true }
local cpp_plan = assert(widgets.plan(ctx, state))
assert(cpp_plan.include == "#include <QPushButton>" and cpp_plan.preview[1] == cpp_plan.include)
assert(cpp_plan.child_start == cpp_plan.start + 1)
local with_header = cpp .. "\n#include <QtWidgets/QPushButton>"
assert(not widgets.plan({ source = with_header }, state).include)
state.builtins = nil
state.parent, state.rowspan, state.colspan = nodes.grid, 1, 1
state.grid_row = 0
assert(panel.validate(tree, state):find("label"))
state.grid_row = 1
assert(not panel.validate(tree, state))
state.name = "cancel"
assert(panel.validate(tree, state):find("名称已存在"))
local order = L.scan({
    source = [[
    auto *box = new QHBoxLayout(this);
    auto *one = new QPushButton(this);
    auto *two = new QPushButton(this);
    box -> addWidget( two );
    box->addWidget(one);
    auto *form = new QFormLayout();
    auto *name = new QLineEdit(this);
    form->addRow(tr("用户名"), name);
]],
})
assert(order[2].name == "two" and order[3].name == "one")
assert(order[5].props.text == "用户名" and order[6].column == 1)

-- Open a standalone form, without a C++ file or an external picker plugin.
local api = vim.api
local file = vim.fn.tempname() .. ".ui"
vim.fn.writefile(vim.split(xml, "\n"), file)
vim.cmd("tabedit " .. vim.fn.fnameescape(file))
local buf = api.nvim_get_current_buf()
local select_fn, input_fn, notify = vim.ui.select, vim.ui.input, vim.notify
local ok, err = pcall(function()
    local selects, warning = 0, nil
    vim.notify = function(message)
        warning = message
    end
    vim.ui.select = function(items, opts, cb)
        selects = selects + 1
        cb(items[1])
    end
    vim.ui.input = function(_, cb)
        cb("A & B")
    end
    local function key(keys)
        api.nvim_feedkeys(api.nvim_replace_termcodes(keys, true, false, true), "mx", false)
    end
    local function contents()
        return table.concat(api.nvim_buf_get_lines(buf, 0, -1, false), "\n")
    end
    widgets.insert(file)
    assert(vim.bo.filetype == "qt_widget_panel")
    assert(selects == 0, "opening the panel should not ask any questions")
    key("<Tab>j<Tab>q")
    assert(buf == api.nvim_get_current_buf() and contents() == xml and not vim.bo[buf].modified)
    widgets.insert(file)
    key("jjjjjjjj<Left>s")
    assert(warning:find("占用") and contents() == xml)
    key("<Right>s")
    assert(selects == 0 and api.nvim_get_current_buf() == buf)
    assert(contents():find('name="pushButton"', 1, true))
    assert(table.concat(vim.fn.readfile(file), "\n") == xml)
    local target = L.ui(contents())[3]
    widgets.properties(file, target)
    assert(contents():find("<string>A &amp; B</string>", 1, true))
    assert(not contents():find("姓名"))
    assert(L.ui(contents())[3].props.minimumSize == "80x24")
    widgets.properties(file, L.ui(contents())[4])
    assert(L.ui(contents())[4].props.text == "A & B")
    local previous = selects
    widgets.insert(file)
    key("2tv")
    local function screen()
        local lines = {}
        for _, win in ipairs(api.nvim_list_wins()) do
            local b = api.nvim_win_get_buf(win)
            if vim.bo[b].filetype == "qt_widget_panel" then
                vim.list_extend(lines, api.nvim_buf_get_lines(b, 0, -1, false))
            end
        end
        return table.concat(lines, "\n")
    end
    assert(screen():find("A &amp; B", 1, true) and screen():find('class="QLabel"', 1, true))
    key("va")
    assert(contents():find('name="label2"', 1, true))
    assert(screen():find("label3") and vim.bo.filetype == "qt_widget_panel")
    key("s")
    assert(contents():find('name="label3"', 1, true) and selects == previous)
    local before = contents()
    widgets.insert(file)
    api.nvim_buf_set_lines(buf, 0, 0, false, { "<!-- external edit -->" })
    key("s")
    assert(contents() == "<!-- external edit -->\n" .. before and warning:find("已改动"))
    require("qt-assistant.ui").show_main_interface()
    assert(vim.bo.filetype == "qt_assistant_menu" and vim.wo.wrap == false)
    key("q")
    assert(api.nvim_get_current_buf() == buf)
    require("qt-assistant.ui").show_main_interface()
    key("i")
    assert(vim.bo.filetype == "qt_widget_panel")
    key("q")
end)
vim.ui.select, vim.ui.input, vim.notify = select_fn, input_fn, notify
vim.cmd("tabclose!")
api.nvim_buf_delete(buf, { force = true })
vim.fn.delete(file)
assert(ok, err)
print("Qt widget source, layout, insertion, cancellation and stale edits passed")
