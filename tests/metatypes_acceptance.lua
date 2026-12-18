local meta = require("qt-assistant.core.metatypes")
local function eq(got,expected)
    assert(vim.deep_equal(got, expected), vim.inspect(got) .. " ~= " .. vim.inspect(expected))
end
local payload = [[
namespace vision {
struct Result { int shot; };
class Worker {
    Q_OBJECT
Q_SIGNALS:
    void ready(
        const Result &value, int channel, QString note);
public:
    void notASignal(Result value);
};
}
]]
local queued = [[// ignored line
QObject::connect(worker, &vision::Worker::ready,
                 view, [view, worker](const vision::Result &r, int seq) { view->show(r, seq); },
                 Qt::QueuedConnection);]]
local found = meta.analyze(queued, {payload})
eq(#found, 1)
eq({found[1].row,found[1].signal,found[1].type,found[1].declared}, {2,"ready","vision::Result",false})
eq(#meta.analyze(queued:gsub("QueuedConnection", "BlockingQueuedConnection"), {payload}), 1)
eq(#meta.analyze(queued:gsub("QueuedConnection", "DirectConnection"), {payload}), 0)
eq(#meta.analyze(queued:gsub("QueuedConnection", "AutoConnection"), {payload}), 0)
eq(#meta.analyze(queued:gsub(",%s*Qt::QueuedConnection", ""), {payload}), 0)
eq(#meta.analyze(queued:gsub("Worker::ready", "Worker::notASignal"), {payload}), 0)
eq(#meta.analyze(queued, {payload, 'qRegisterMetaType<vision::Result>("vision::Result");'}), 0)
eq(#meta.analyze(queued, {payload, '// qRegisterMetaType<vision::Result>();'}), 1)
eq(#meta.analyze(queued, {payload, 'auto s=R"qq(qRegisterMetaType<vision::Result>())qq";'}), 1)
eq(#meta.analyze(queued, {payload, 'qRegisterMetaType<other::Result>();'}), 1)
eq(#meta.analyze("/*" .. queued .. "*/", {payload}), 0)
eq(#meta.analyze(queued, {(payload:gsub("public:", "void ready(int); public:"))}), 0)
eq(#meta.analyze(queued, {payload, "namespace other { class Worker {}; }"}), 0)
local decl = meta.analyze(queued, {payload, 'Q_DECLARE_METATYPE(vision::Result)' })
eq(decl[1].declared, true)
assert(not table.concat(meta.instructions(decl[1]), "\n"):find("Q_DECLARE_METATYPE(vision::Result)",1,true))

local legacy = "QObject::connect(w, SIGNAL(ready(vision::Result)), x, SLOT(accept(vision::Result)), Qt::QueuedConnection);"
eq(#meta.analyze(legacy, {payload}),1)
eq(#meta.analyze(legacy:gsub("vision::Result", "Unknown"), {payload}),0)
eq(#meta.analyze(legacy:gsub("vision::Result", "QString"), {payload}),0)
eq(#meta.analyze(legacy:gsub("vision::Result", "vision::Result*"), {payload}),0)
eq(#meta.analyze(queued, {(payload:gsub(" &value", "&"))}),1)
eq(#meta.analyze("connect(w, &Worker::ready, x, &View::slot, Qt::QueuedConnection);",
    {"struct Result {}; class Worker { signals: void ready(Result) const; };"}),1)

if arg[1] then
    local broken = vim.system({ arg[1] }, { text=true }):wait(3000)
    local fixed = vim.system({ arg[1], "--registered" }, { text=true }):wait(3000)
    eq(broken.code,0) -- receiver did not receive an unregistered Probe
    assert(broken.stderr:find("Cannot queue arguments of type 'Probe'",1,true))
    eq(fixed.code,0) -- receiver received shot 42
    assert(not fixed.stderr:find("Cannot queue arguments",1,true))
end

local saw = {}
local watch = meta.runtime_watcher(function(t) saw[#saw+1]=t end)
watch("stderr", "QObject::connect: Cannot queue ar")
watch("stdout", "guments of type 'Other'\n")
watch("stderr", "guments of type 'vision::Res")
watch("stderr", "ult'\n")
watch("stderr", "QObject::connect: Cannot queue arguments of type 'vision::Result'\n")
watch("stderr", "note: different message\nQObject::connect: Cannot queue arguments of type 'QList<Foo>'\n")
eq(saw, {"vision::Result","QList<Foo>"})
assert(meta.runtime_message("vision::Result"):find('qRegisterMetaType<vision::Result>("vision::Result")',1,true))
assert(not meta.runtime_message("QList<Foo>"):find('qRegisterMetaType<QList<Foo>>',1,true))

local root = vim.fn.tempname()
vim.fn.mkdir(root .. "/include", "p")
vim.fn.mkdir(root .. "/build", "p")
local source = root .. "/main.cpp"
local function write(name, contents) vim.fn.writefile(vim.split(contents, "\n",{plain=true}), name) end
write(source, queued)
write(root .. "/include/Worker.h", payload)
write(root .. "/build/Worker.h", payload .. "\nqRegisterMetaType<vision::Result>();")
local old_ui, old_notify = vim.ui.select, vim.notify
local notices = {}
vim.notify = function(msg) notices[#notices+1]=msg end
local ok, failure = xpcall(function()
    require("qt-assistant").setup({ project_root=root, enable_default_keymaps=false })
    vim.cmd.edit(vim.fn.fnameescape(source))
    local cpp = vim.api.nvim_get_current_buf()
    vim.ui.select = function(items, _, cb) eq(#items,1); cb(items[1]) end
    vim.cmd.QtCheckMetaTypes()
    eq(vim.diagnostic.get(cpp)[1].lnum,1)
    local guide = table.concat(vim.api.nvim_buf_get_lines(0,0,-1,false), "\n")
    assert(guide:find("Q_DECLARE_METATYPE(vision::Result)",1,true))
    assert(guide:find('qRegisterMetaType<vision::Result>("vision::Result")',1,true))
    eq(vim.bo.modifiable,false)
    vim.cmd.close()
    local reg = root .. "/register.cpp"
    write(reg, "// not registered yet")
    local scratch = vim.fn.bufadd(reg)
    vim.fn.bufload(scratch)
    vim.api.nvim_buf_set_lines(scratch,0,-1,false,{'qRegisterMetaType<vision::Result>("vision::Result");'})
    vim.cmd.QtCheckMetaTypes()
    eq(#vim.diagnostic.get(cpp), 0)
    eq(vim.fn.readfile(reg)[1], "// not registered yet")
    vim.api.nvim_buf_delete(scratch,{force=true})
    vim.ui.select = function(_,_,cb) cb(nil) end
    vim.cmd.QtCheckConnections()
    eq(#vim.diagnostic.get(cpp),1)
    eq(table.concat(vim.fn.readfile(source),"\n"),queued)

    -- Actual child process through the plugin's output capture. A real Qt
    -- fixture can be passed as arg[1]; otherwise use an exact warning sample.
    local run = require("qt-assistant.core.run_output")
    local argv = arg[1] and { arg[1] } or { "sh", "-c",
        "printf \"QObject::connect: Cannot queue ar\" >&2; sleep 0.05;" ..
        "printf \"guments of type 'Probe'\\nQObject::connect: Cannot queue arguments of type 'Probe'\\n\" >&2" }
    assert(run.start(argv,root,false,nil,{kind="project"}))
    assert(vim.wait(3500,function()
        for _,notice in ipairs(notices) do
            if notice:find("Qt 运行时未能排队传递 Probe",1,true) then return true end
        end
        return false
    end,15), vim.inspect(notices))
    local count=0
    for _,notice in ipairs(notices) do
        if notice:find("Qt 运行时未能排队传递 Probe",1,true) then count=count+1 end
    end
    eq(count,1)
end, debug.traceback)
vim.ui.select, vim.notify = old_ui, old_notify
vim.fn.delete(root,"rf")
assert(ok, failure)
print("PASS metatype detection, original commands, guide, and captured child " .. (arg[1] and "Qt warning" or "warning sample"))
