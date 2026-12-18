-- Requires nvim-dap and a real supported debugger on PATH. Build tests/fixtures/dap first.
-- Run: nvim --headless -n -i NONE -u tests/minimal_init.lua -l tests/dap_acceptance.lua DIR DAP_RTP
local root = vim.fs.normalize(vim.fn.fnamemodify(assert(arg[1], 'missing Qt fixture root'), ':p')):gsub('/$','')
vim.opt.runtimepath:prepend(assert(arg[2], 'missing nvim-dap checkout'))
local binding_only = arg[3] == '--binding-only'
local dap = require('dap')
dap.set_log_level('TRACE')
local qt = require('qt-assistant')
local qt_debug = require('qt-assistant.core.debug')
local source = root .. '/main.cpp'
qt.setup({project_root=root, build_system='cmake', enable_default_keymaps=false, docs={auto_bootstrap=false}})
vim.cmd.edit(vim.fn.fnameescape(source))
vim.bo.filetype = 'cpp'
local function wait_for(label, test)
    assert(vim.wait(12000, test, 15), 'timeout: ' .. label)
end
local function line_of(marker)
    for i, line in ipairs(vim.fn.readfile(source)) do if line:find(marker,1,true) then return i end end
    error('missing marker ' .. marker)
end
local stop_line, step_line = line_of('// DAP breakpoint'), line_of('// DAP step')
local paused, verified, exited, terminated = {}, nil, nil, false
local id = 'qt-debug-regression'
dap.listeners.after.setBreakpoints[id] = function(_, err, response)
    if not err and response and response.breakpoints and response.breakpoints[1] then
        verified = response.breakpoints[1].verified
    end
end
dap.listeners.after.event_stopped[id] = function(_, event) paused[#paused+1] = event end
dap.listeners.after.event_exited[id] = function(_, event) exited = event.exitCode end
dap.listeners.after.event_terminated[id] = function() terminated = true end
dap.listeners.after.event_breakpoint[id] = function(_, event)
    if event.breakpoint and event.breakpoint.verified then
        verified = true
    end
end
local function request(session, command, args)
    local done, result, failure = false
    session:request(command, args, function(err, body)
        failure, result, done = err, body, true
    end)
    wait_for(command, function() return done end)
    assert(not failure, vim.inspect(failure))
    return result
end
local function frame(event)
    local session = assert(dap.session(), 'missing session')
    local trace = request(session, 'stackTrace', {threadId = assert(event.threadId), startFrame=0, levels=1})
    return session, assert(trace.stackFrames[1], 'missing frame')
end
local function value(session, fid)
    local result = request(session, 'evaluate', {expression='counter', frameId=fid, context='watch'})
    return assert(tonumber(result.result), vim.inspect(result))
end
vim.api.nvim_win_set_cursor(0,{stop_line,0})
dap.toggle_breakpoint()
assert(qt_debug.toolchain().selected, 'no DAP adapter selected')
vim.cmd.QtDebug()
wait_for('debugger acknowledgment of the breakpoint', function() return verified == true end)
if binding_only then
    print('PASS binding-only: the real adapter reported the source breakpoint as verified')
    print('Not a breakpoint-hit, stepping, or variable-evaluation test')
    local current = dap.session()
    if current then dap.disconnect({terminateDebuggee=true}) end
    vim.wait(1500, function() return dap.session() == nil end, 15)
    return
end
wait_for('first breakpoint or process exit', function() return #paused >= 1 or terminated end)
assert(paused[1], 'debuggee exited without a breakpoint stop (adapter verified binding)')
assert(paused[1].reason == 'breakpoint', vim.inspect(paused[1]))
assert(verified == true, 'breakpoint was not verified')
local session, f1 = frame(paused[1])
assert(f1.line == stop_line and vim.fs.normalize(f1.source.path)==source, vim.inspect(f1))
assert(value(session, f1.id) == 41)
dap.step_over()
wait_for('step over', function() return #paused >= 2 end)
local session2, f2 = frame(paused[2])
assert(f2.line==step_line and value(session2, f2.id)==42, vim.inspect(f2))
dap.continue()
wait_for('exit', function() return exited ~= nil and terminated end)
assert(exited==0, 'Qt fixture returned ' .. tostring(exited))
print(('PASS %s: breakpoint verified, %s:%d counter=41, step %d counter=42, exit=0')
    :format(qt_debug.toolchain().selected, f1.source.name or 'main.cpp', stop_line, step_line))
