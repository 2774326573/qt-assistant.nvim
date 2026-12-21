-- Session preview test. Uses only in-memory source strings and scratch buffers.
local api = vim.api
local layout = require("qt-assistant.core.widget_layout")
local instances = require("qt-assistant.core.widget_instances")
local sim = require("qt-assistant.core.widget_simulation")
local structure = require("qt-assistant.core.widget_structure")
local source = [[
auto* root = new QVBoxLayout(this);
for (int i=0; i<2; ++i) {
  auto* label = new QLabel("-", this);
  label->setAlignment(Qt::AlignCenter);
  labels[i] = label;
  root->addWidget(label);
}
labels[0]->setText(stats.score);
labels[1]->setText(stats.ok);
auto* info = new QLabel(this);
info->setText(cameraName);
]]
local function view(path)
    local ctx = {source=source,cpp=path}
    local tree = layout.scan(ctx)
    local expanded = instances.expand(tree)
    sim.bind(expanded,ctx)
    local by = {}
    for _, node in ipairs(expanded) do by[node.display_name or node.name] = node end
    return by,tree
end
local a,tree = view("session-first.cpp")
local n, sibling = a["label[0]"], a["label[1]"]
assert(n.bindings.text == "stats.score" and sibling.bindings.text == "stats.ok")
local function key(k)
    api.nvim_feedkeys(api.nvim_replace_termcodes(k,true,false,true),"x",false)
end
local answer
local function update() end
vim.ui.input = function(_,cb) cb(answer) end
sim.inspect(n,update)
answer = "97.5"
key("V")
assert(structure.content(n) == "97.5" and not sibling.preview_props)
answer = "Pass"
key("t")
assert(structure.content(n) == "Pass")
answer = "Qt::AlignRight"
key("j<CR>")
assert(n.preview_props.alignment == answer and sibling.props.alignment == "Qt::AlignCenter")
vim.ui.select = function(keys,_,cb)
    assert(vim.tbl_contains(keys,"enabled"))
    cb("enabled")
end
answer = "false"
key("a")
assert(n.preview_props.enabled == "false" and n.props.enabled == nil)
key("q")
local reopened = view("session-first.cpp")
assert(reopened["label[0]"].preview_props.enabled == "false")
assert(structure.content(reopened["label[0]"]) == "Pass")
assert(not view("session-other.cpp")["label[0]"].preview_props)
assert(tree[2].props.text == "-" and tree[2].props.alignment == "Qt::AlignCenter")
answer = nil
sim.action(n,"t",update)
assert(structure.content(n) == "Pass")
sim.action(n,"R",update)
assert(not view("session-first.cpp")["label[0]"].preview_props)
assert(structure.content(n):find("stats.score",1,true))
answer = "Camera A"
sim.action(a.info,"V",update)
assert(structure.content(a.info) == "Camera A" and a.info.props.text == "cameraName")
print("Isolated preview, property editor, simulated values, cancel and reset passed")
