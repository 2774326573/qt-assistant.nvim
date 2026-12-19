-- nvim --headless -u NONE -i NONE -n -l tests/dynamic_widgets.lua [fixture directory]
vim.opt.rtp:prepend(vim.fn.getcwd())
local dynamic = require("qt-assistant.core.dynamic_widgets")
local xml = [[<ui>
 <widget class="QWidget" name="Window">
  <layout class="QVBoxLayout" name="box">
   <item><widget class="QPushButton" name="button"/></item>
   <item><widget class="QStackedWidget" name="stack"/></item>
  </layout>
 </widget>
</ui>]]
local ctx = {
    xml = xml,
    source = [[
#include <QApplication>
#include <QVBoxLayout>
#include <QPushButton>
#include <QLabel>
#include <QStackedWidget>
#include <cassert>
struct Page : QWidget { using QWidget::QWidget; };
struct Window : QWidget {
    QVBoxLayout *box;
    QPushButton *button;
    QStackedWidget *stack;
    void setupUi(QWidget *) {
        box = new QVBoxLayout(this);
        box->setObjectName("box");
        button = new QPushButton(this);
        button->setObjectName("button");
        box->addWidget(button);
        stack = new QStackedWidget(this);
        stack->setObjectName("stack");
        box->addWidget(stack);
    }
    void init() { setupUi(this); }
};
int main(int argc, char **argv) {
    QApplication app(argc, argv);
    Window window;
    window.init();
    assert(!window.findChild<QWidget *>("page"));
    assert(window.findChild<QLabel *>("external"));
    window.button->click();
    window.button->click();
    assert(window.stack->count() == 1);
    assert(window.stack->currentWidget()->objectName() == "page");
    assert(window.findChild<QLabel *>("replacement"));
    assert(!window.findChild<QWidget *>("original"));
    assert(!window.findChild<QWidget *>("temporary"));
    return 0;
}]],
}
local function named(list, name)
    for _, item in ipairs(list) do
        if item.name == name then
            return item
        end
    end
    error(name)
end
local function add(spec)
    local m = dynamic.analyze(ctx)
    spec.op = spec.op or "add"
    spec.target = named(spec.op == "add" and m.targets or m.widgets, spec.target)
    spec.trigger = spec.trigger and named(m.signals, spec.trigger) or {}
    local lines = dynamic.generate(ctx, m, spec)
    ctx.source = table.concat(lines, "\n")
    if spec.name then
        assert(dynamic.analyze(ctx).names[spec.name])
    end
end
add({ kind = "Page", header = "page.h", name = "page", target = "stack", trigger = "button" })
add({ file = "external.ui", name = "external", target = "box" })
add({ kind = "QWidget", name = "original", target = "box" })
add({ op = "replace", kind = "QLabel", name = "replacement", target = "original" })
add({ kind = "QLabel", name = "temporary", target = "box" })
add({ op = "remove", target = "temporary" })
assert(ctx.source:find("loader.load", 1, true))
assert(ctx.source:find("connect(senderWidget, &QPushButton::clicked", 1, true))
assert(ctx.source:find("layout->replaceWidget", 1, true))
local m = dynamic.analyze(ctx)
local pageTrigger = named(m.signals, "stack")
pageTrigger.index = 1
local code = table.concat(
    dynamic.generate(
        ctx,
        m,
        { op = "add", target = named(m.targets, "box"), trigger = pageTrigger, name = "another", kind = "QWidget" }
    ),
    "\n"
)
assert(code:find("if (index == 1)", 1, true))
if arg[1] then
    local function put(name, text)
        assert(vim.fn.writefile(vim.split(text, "\n"), arg[1] .. "/" .. name) == 0)
    end
    put("main.cpp", ctx.source)
    put("page.h", "#pragma once")
    put("external.ui", [[<ui version="4.0"><class>Label</class><widget class="QLabel" name="label"/></ui>]])
end
print("Dynamic widget generation passed")

-- Drive the actual asynchronous picker and preview using a disposable form.
local api = vim.api
local base = vim.fn.tempname()
local source = "void Window::init() { ui->setupUi(this); }"
vim.fn.writefile({ source }, base .. ".cpp")
vim.fn.writefile(vim.split(xml, "\n"), base .. ".ui")
vim.cmd("edit " .. vim.fn.fnameescape(base .. ".cpp"))
local b = api.nvim_get_current_buf()
local old_select, old_input = vim.ui.select, vim.ui.input
vim.ui.select = function(items, _, cb)
    for _, item in ipairs(items) do
        if item.mode == "dynamic" or item.kind == "QLabel" or item.name == "box" or item.signal == "clicked" then
            return cb(item)
        end
    end
    error("Unexpected picker: " .. vim.inspect(items))
end
vim.ui.input = function(_, cb)
    cb("lazyLabel")
end
local function preview()
    require("qt-assistant.core.widgets").insert()
    assert(vim.wait(1500, function()
        return vim.bo.filetype == "diff"
    end))
    assert(table.concat(api.nvim_buf_get_lines(0, 0, -1, false), "\n"):find("new QLabel", 1, true))
end
preview()
vim.cmd("normal q")
assert(api.nvim_get_current_buf() == b and not vim.bo.modified)
preview()
vim.cmd("normal y")
assert(api.nvim_get_current_buf() == b and vim.bo.modified)
assert(table.concat(api.nvim_buf_get_lines(b, 0, -1, false), "\n"):find("lazyLabel", 1, true))
assert(vim.fn.readfile(base .. ".cpp")[1] == source)
vim.ui.select, vim.ui.input = old_select, old_input
vim.cmd("bwipeout!")
vim.fn.delete(base .. ".cpp")
vim.fn.delete(base .. ".ui")
print("Dynamic wizard preview, cancel and apply passed")
