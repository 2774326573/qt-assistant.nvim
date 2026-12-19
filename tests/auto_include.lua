vim.opt.rtp:prepend(vim.fn.getcwd())
local api = vim.api
local inc = require("qt-assistant.core.auto_include")
local kit = vim.fn.tempname()
local incdir = kit .. "/include/QtCore"
vim.fn.mkdir(incdir, "p")
vim.fn.mkdir(kit .. "/include/QtWidgets", "p")
vim.fn.writefile({ '#include "qdebug.h"' }, incdir .. "/QDebug")
vim.fn.writefile({ '#include "qstring.h"' }, incdir .. "/QString")
vim.fn.writefile({ '#include "qpushbutton.h"' }, kit .. "/include/QtWidgets/QPushButton")
require("qt-assistant.core.config").setup({ qt_discovery = { roots = { kit } } })
local function check(lines, expected, anchor)
    local at, added = inc.plan(lines, 1, #lines)
    assert(vim.deep_equal(added or {}, expected), vim.inspect({ lines, added }))
    if anchor then
        assert(at == anchor, at)
    end
end
check({ "qDebug" }, { "#include <QDebug>" }, 0)
check({ "QString s;" }, { "#include <QString>" }, 0)
check({ "/* copyright", " * license", " */", "qWarning();" }, { "#include <QDebug>" }, 0)
check({ "#include <QtCore/QDebug>", "qDebug() << 1;" }, {})
check({ '#include "qdebug.h"', "qWarning();" }, {})
check({ "#include <QtCore>", "qDebug(); QString s;" }, {})
check({ "// qDebug", 'auto s = "qDebug";', "/*", "qWarning();", "*/", 'auto x=R"abc(', "qInfo()", ')abc";' }, {})
check({ "#pragma once", "qInfo(); qDebug(); qCritical();" }, { "#include <QDebug>" }, 1)
check(
    { "#ifndef F_H", "#define F_H", "#include <QObject>", "QString s; QPushButton *b;", "QImaginary fake;", "#endif" },
    { "#include <QPushButton>", "#include <QString>" },
    3
)
check({ "#include <QObject>", "class QPushButton;", "obj.qDebug();" }, {})
inc.setup()
vim.bo.filetype = "cpp"
local function typekeys(s)
    api.nvim_feedkeys(vim.keycode(s), "xt", false)
end
typekeys("iqDebug<Esc>")
assert(vim.fn.getline(1) == "#include <QDebug>", vim.inspect(api.nvim_buf_get_lines(0, 0, -1, false)))
assert(vim.fn.line(".") == 2 and vim.fn.col(".") == 6)
typekeys("u")
assert(vim.fn.line("$") == 1 and vim.fn.getline(1) == "")
typekeys("iqDebug() << 1;<Esc>")
typekeys("oqWarning();<Esc>")
assert(vim.fn.line("$") == 3)
vim.b.qt_auto_include = false
typekeys("oQString s;<Esc>")
assert(vim.fn.line("$") == 4)
vim.b.qt_auto_include = true
typekeys("oQPushButton *button;<Esc>")
assert(vim.fn.getline(2) == "#include <QPushButton>")
vim.cmd("enew!")
vim.bo.filetype = "cpp"
vim.cmd("file " .. vim.fn.fnameescape(kit .. "/example.cpp"))
typekeys("iqDebug()<C-o>:write<CR><Esc>")
assert(vim.fn.readfile(kit .. "/example.cpp")[1] == "#include <QDebug>")
vim.fn.delete(kit, "rf")
print("Qt auto include checks passed")
