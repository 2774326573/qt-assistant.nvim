local layout = require("qt-assistant.core.widget_layout")
local preview = require("qt-assistant.core.widget_instances")
local structure = require("qt-assistant.core.widget_structure")
local tree = layout.scan({source=[[
auto* grid = new QGridLayout(this);
const QStringList titles = {"First", "Second", "Third"};
const QStringList tips = {"A", "B", "C"};
for (int i=0; i<titles.size(); ++i) {
    auto* tile = new QWidget(this);
    auto* box = new QVBoxLayout(tile);
    auto* caption = new QLabel(titles[i], tile);
    caption->setAlignment(Qt::AlignCenter);
    caption->setToolTip(tips.at(i));
    box->addWidget(caption);
    auto* val = new QLabel("-",tile);
    values[i] = val;
    box->addWidget(val);
    grid->addWidget(tile, i, 0);
    for (int j=2; j>=1; --j) {
        auto* tag = new QLabel(titles[j], tile);
        box->addWidget(tag);
    }
}
values[0]->setText(stats.first);
values[1]->setText(QStringLiteral("Ready"));
values[2]->setEnabled(false);
for (int x=0; x<values.size(); ++x) {
    values[x]->setStyleSheet(theme(x));
}
for (auto p : paths) { auto* thumb = new QToolButton(this); }
for (int k=0;k<10000;k++) { auto* lots = new QLabel(this); }
]]})
local view = preview.expand(tree)
local outline = structure.new(view)
local by = {}
for _, n in ipairs(view) do by[n.display_name or n.name] = n end
assert(by["tile[1]"].row == 1 and by["tile[1]"].column == 0)
assert(by["caption[1]"].parent.parent == by["tile[1]"])
assert(by["caption[1]"].props.text == "Second" and by["caption[1]"].props.toolTip == "B")
assert(by["caption[2]"].props.alignment == "Qt::AlignCenter")
assert(by["val[0]"].props.text:find("stats.first",1,true))
assert(by["val[1]"].props.text == "Ready" and by["val[2]"].props.enabled == "false")
assert(by["val[2]"].props.styleSheet:find("theme(2)",1,true))
assert(by["tag[1][2]"].props.text == "Third" and by["tag[1][1]"].props.text == "Second")
assert(by["tag[1][2]"].parent == by["box[1]"])
assert(by.thumb.repetitions == "?" and by.lots.repetitions == "10000")
for _, n in ipairs(outline:targets("cpp","QLabel")) do assert(not n.instance) end
for _, n in ipairs(tree) do
    assert(not n.instance)
    if n.name == "val" then assert(n.props.text == "-" and not n.props.enabled) end
end
assert(#preview.expand(tree) == #view)
print("Loop preview hierarchy, properties, grid, dynamic text and limits passed")
