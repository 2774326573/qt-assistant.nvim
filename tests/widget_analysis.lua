-- Run from the plugin root with nvim --headless -u NONE -i NONE -n --cmd "set rtp^=." -l tests/widget_analysis.lua
local layout = require("qt-assistant.core.widget_layout")
local structure = require("qt-assistant.core.widget_structure")
local dir = vim.fn.tempname()
vim.fn.mkdir(dir .. "/include", "p")
vim.fn.mkdir(dir .. "/src", "p")
local function fixture(name, body)
    local path = dir .. "/" .. name
    assert(vim.fn.writefile(vim.split(body, "\n"), path) == 0)
    return path
end
local function run()
    fixture("include/base.hpp", [[
#pragma once
class Surface : public QWidget {};
struct Tag {};
class Data : public QObject {};
]])
    fixture("include/cards.h", [[
#include "base.hpp"
class Dial final : public Tag, public Surface {};
class Legend : public QLabel {};
Dial* makeDial(QWidget* parent);
Legend* makeTitle(QString label, QWidget* parent);
]])
    fixture("src/cards.cpp", [[
#include "cards.h"
Dial* makeDial(QWidget* parent) { auto* d = new Dial(parent); return d; }
Legend* makeTitle(QString label, QWidget* parent) { return new Legend(label, parent); }
auto wrapper(QWidget* p) { return makeDial(p); }
auto ambiguous(int x) { return new QCheckBox(); }
auto ambiguous(bool x) { return new QSpinBox(); }
auto cycle() { return cycle(); }
]])
    local source = [[
#include "cards.h"
void build() {
  auto* root = new QVBoxLayout(this);
  auto* knob = new Dial(this);
  auto* made = makeDial(this);
  auto* nested = wrapper(this);
  auto* title = makeTitle("Start", this);
  auto* invalid = new Data();
  auto* skip = ambiguous(true);
  auto* ignored = cycle();
  root->addWidget(made);
  root->insertWidget(0, title);
  const QStringList labels = {"Red", "Blue", "Green"};
  for (const auto &label : labels) {
    auto* item = makeTitle(label, this);
  }
  constexpr int count = 3;
  for (int i=1; i<count; ++i) {
    auto* cell = new QLabel(labels.at(i), this);
    for (int j=0; j<=4; j+=2) {
      auto* button = new QPushButton(this);
    }
  }
  for (int i=2; i>=0; --i) { auto* back = new QLabel(labels[i], this); }
  for (auto x : runtime) { auto* live = new Dial(this); }
  // auto* comment = new Dial();
  auto* last = new QLabel(labels[i], this);
}
]]
    local tree = layout.scan({cpp=fixture("src/main.cpp",source),source=source})
    local by = {}
    for _, n in ipairs(tree) do by[n.name] = n end
    assert(by.knob.base_kind == "QWidget")
    assert(by.made.kind == "Dial" and by.nested.kind == "Dial")
    assert(by.made.origin:match("cards.cpp$") and by.made.origin_line == 2 and by.made.start_line == 5)
    assert(by.title.props.text == "Start" and by.title.parent == by.root)
    assert(tree[2] == by.title and tree[3] == by.made)
    assert(not (by.invalid or by.skip or by.ignored or by.comment))
    assert(by.item.labels[2] == "Blue" and by.item.repetitions == "3")
    assert(by.cell.repetitions == "2" and by.cell.labels[1] == "Blue")
    assert(by.button.repetitions == "2 × 3")
    assert(by.back.labels[1] == "Green" and by.back.labels[3] == "Red")
    assert(by.live.repetitions == "?" and not by.last.repetitions and not by.last.labels)
    local outline = structure.new(tree)
    assert(outline:label(by.made):find("cards.cpp:2",1,true))
    assert(outline:label(by.title):find("Start",1,true))
end
local ok, err = xpcall(run,debug.traceback)
vim.fn.delete(dir,"rf")
assert(ok,err)
print("Widget inheritance, file traversal, factories and loops passed")
