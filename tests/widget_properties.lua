local P = require("qt-assistant.core.widget_properties")
local M = require("qt-assistant.core.property_model")
local L = require("qt-assistant.core.widget_layout")
local function contains(s, q)
    assert(s:find(q, 1, true), q .. " missing in " .. s)
end
local function fixture(kind, body)
    local tag = kind:match("Layout$") and "layout" or "widget"
    return '<ui version="4.0"><class>Example</class>\n<widget class="QWidget" name="Example">\n <'
        .. tag
        .. ' class="'
        .. kind
        .. '" name="subject">'
        .. (body or "")
        .. "</"
        .. tag
        .. ">\n</widget></ui>"
end
local function ui(s)
    return M.ui(s, L.ui(s)[2])
end
local function cpp(s)
    return M.cpp(s, L.scan({ source = s })[1])
end
local samples = {
    QLineEdit = {
        placeholderText = ' Name && "ID" ',
        text = "Text",
        readOnly = "true",
        clearButtonEnabled = "true",
        maxLength = "42",
        echoMode = "QLineEdit::Password",
        alignment = "Qt::AlignRight|Qt::AlignVCenter",
        cursor = "Qt::IBeamCursor",
        font = "Arial,12,true,false",
        sizePolicy = "Expanding,Preferred,2,3",
        minimumSize = "40x18",
        maximumSize = "700x300",
        geometry = "1,2 300x40",
        styleSheet = "color: red;\nmargin: 1px;",
        locale = "Chinese,China",
        palette = "Window=#123456,WindowText=#abcdef",
    },
    QGroupBox = { title = "Options", checkable = "true", checked = "false" },
    QCheckBox = { checked = "true", tristate = "true" },
    QPushButton = { icon = ":/app/save.png", checkable = "true", checked = "true", shortcut = "Ctrl+S", iconSize = "22x22" },
    QLabel = { wordWrap = "true", pixmap = ":/image.png", scaledContents = "true" },
    QComboBox = { items = '["one","two"]', currentIndex = "1", editable = "true" },
    QListWidget = {
        items = '["A","B"]',
        isWrapping = "true",
        showDropIndicator = "true",
        selectionMode = "QAbstractItemView::ExtendedSelection",
    },
    QTreeWidget = { headerLabels = '["A","B"]', columnCount = "2" },
    QTableWidget = {
        rowCount = "2",
        columnCount = "2",
        horizontalHeaderLabels = '["A","B"]',
        verticalHeaderLabels = '["C","D"]',
        showGrid = "false",
    },
    QGridLayout = { contentsMargins = "1,2,3,4", horizontalSpacing = "9", verticalSpacing = "8" },
    QFormLayout = { spacing = "5", fieldGrowthPolicy = "QFormLayout::AllNonFixedFieldsGrow" },
    QDateEdit = { date = "2024-02-29", displayFormat = "yyyy-MM-dd", calendarPopup = "true" },
    QDateTimeEdit = { dateTime = "2025-12-31 12:03:54" },
    QTimeEdit = { time = "08:30:00" },
    QSpinBox = { minimum = "-1", maximum = "500", value = "88", showGroupSeparator = "true", prefix = "$" },
    QSlider = { orientation = "Qt::Horizontal", tickInterval = "5" },
    QPlainTextEdit = { plainText = "Line1\nLine2", tabStopDistance = "44" },
}
local output = vim.env.QT_PROPERTIES_FIXTURE
local statements = { "#include <QtWidgets>", "struct Sample : QWidget {" }
for kind, changes in pairs(samples) do
    local s = fixture(kind)
    local result = assert(M.plan(ui(s), changes))
    local form = ui(result)
    local code = "void f() {\n    auto *subject = new " .. kind .. "(this);\n}"
    local target = assert(M.plan(cpp(code), changes))
    local source = cpp(target)
    for k, v in pairs(changes) do
        assert(
            form.values[k] == v,
            kind .. " XML " .. k .. " expected " .. v .. " got " .. tostring(form.values[k]) .. "\n" .. result
        )
        assert(
            source.values[k] == v and not source.locked[k],
            kind .. " C++ " .. k .. " expected " .. v .. " got " .. tostring(source.values[k]) .. "\n" .. target
        )
    end
    if output then
        vim.fn.writefile(vim.split(result, "\n"), output .. "/" .. kind .. ".ui")
        table.insert(statements, (target:gsub("void f", "void f" .. kind, 1)))
    end
end
if output then
    table.insert(statements, "};")
    vim.fn.writefile(vim.split(table.concat(statements, "\n"), "\n"), output .. "/properties.cpp")
end
local original = fixture("QLineEdit", '<property name="text"><string notr="true"/></property>')
local edited = assert(M.plan(ui(original), { text = "  A <B>  " }))
contains(edited, '<string notr="true">  A &lt;B&gt;  </string>')
assert(ui(edited).values.text == "  A <B>  ")
assert(not M.plan(ui(original), { maxLength = "2.5" }))
assert(not M.plan(ui(original), { echoMode = "QLineEdit::Bogus" }))
assert(not M.plan(ui(fixture("QSpinBox")), { minimum = "17", maximum = "2" }))
assert(not M.plan(ui(fixture("QDateEdit")), { date = "2023-02-29" }))
local raw = [[void Example::setup() {
    ui->setupUi(this);
    ui->subject->setReadOnly(true); // retain
    ui->subject->setText(makeTitle("user"));
    ui->subject->setMaxLength(5);
    ui->subject->setMaxLength(10);
}]]
local mixed = M.targets({ xml = original, source = raw }, L.scan({ xml = original, source = raw })[2])
assert(mixed.ui.values.text == "" and not mixed.ui.values.readOnly)
assert(mixed.cpp.values.readOnly == "true" and mixed.cpp.locked.text and mixed.cpp.locked.maxLength)
assert(not M.plan(mixed.cpp, { text = "wrong" }))
local changed = assert(M.plan(mixed.cpp, { readOnly = "false", placeholderText = "Hello" }))
contains(changed, "ui->subject->setReadOnly(false); // retain")
contains(changed, 'ui->subject->setPlaceholderText(tr("Hello"));')
contains(assert(M.plan(mixed.cpp, { readOnly = false })), "// retain")
local reset = assert(M.plan(ui(edited), { text = false }))
assert(not reset:find("<property"))
print("Qt .ui and C++ typed property round trips passed")

-- Check every catalog entry, including inherited flags and enum scopes.
local seed = {
    QString = "Hi",
    QKeySequence = "Ctrl+A",
    QStringList = '["One","Two"]',
    QIcon = ":/icon.png",
    QPixmap = ":/img.png",
    QLocale = "Chinese,China",
    QTimeZone = "Asia/Shanghai",
    QUrl = "https://example.org/",
    QDate = "2026-05-21",
    QTime = "11:30:00",
    QDateTime = "2026-05-21 11:30:00",
    QMargins = "1,2,3,4",
    QRect = "10,10 42x45",
    QSize = "25x20",
    QFont = "Arial,12,true,false",
    QSizePolicy = "Preferred,Preferred,0,0",
    QPalette = "Text=#334455",
    bool = "false",
    int = "10",
    double = "0.5",
}
local total = 0
for kind in pairs(P.classes) do
    for key, d in pairs(P.schema(kind)) do
        local val = assert(d.enum and d.enum[1] or seed[d.type], kind .. "." .. key .. ": " .. d.type)
        local enc = assert(P.encode(d, val))
        local rt = P.read_cpp(d, enc.cpp)
        assert(rt == val, kind .. "." .. key .. ": " .. enc.cpp .. " did not round-trip (" .. tostring(rt) .. ")")
        if enc.xml then
            assert(P.read_xml(d, enc.xml) == val, kind .. "." .. key .. " XML " .. enc.xml)
        end
        total = total + 1
    end
end
assert(total > 1100)
print("Validated catalog:", vim.tbl_count(P.classes), "classes,", total, "property entries")
local override = fixture("QLineEdit", '<property name="text"><string>before</string></property>')
local multiple = assert(M.plan(ui(override), { text = "after", placeholderText = "hint" }))
assert(ui(multiple).values.text == "after" and ui(multiple).values.placeholderText == "hint")
local unrelated = raw .. "\nvoid Example::onChange() {\n    ui->subject->setEnabled(false);\n}"
assert(
    M.targets({ xml = original, source = unrelated }, L.scan({ xml = original, source = unrelated })[2]).cpp.locked.enabled
)
local rich = fixture(
    "QComboBox",
    '<item><property name="icon"><iconset>:/a</iconset></property><property name="text"><string>foo</string></property></item>'
)
assert(ui(rich).locked.items)
local custom = fixture("SearchWidget", '<property name="customText"><string>one</string></property>')
contains(assert(M.plan(ui(custom), { customText = "two" })), "<string>two</string>")
local tiny = fixture("QLineEdit", ""):gsub('name="subject"></widget>', 'name="subject"/>')
contains(assert(M.plan(ui(tiny), { placeholderText = "Hint" })), "<string>Hint</string>")
