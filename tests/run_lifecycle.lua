-- Run from plugin root: nvim --headless -u tests/minimal_init.lua -n -i NONE -l tests/run_lifecycle.lua
local output = require("qt-assistant.core.run_output")
vim.cmd("runtime plugin/qt-assistant.lua")
local fixture = vim.fn.tempname()
vim.fn.mkdir(fixture, "p")
local worker = fixture .. "/wait.lua"
vim.fn.writefile({
    'vim.fn.writefile({ arg[2] }, arg[1], "a")',
    'vim.wait(20000, function() return false end, 100)',
}, worker)
local launches = fixture .. "/launches"
local argv = function(token)
    return { vim.v.progpath, "--headless", "-u", "NONE", "-n", "-i", "NONE", "-l", worker, launches, token }
end
local function lines()
    return vim.fn.filereadable(launches) == 1 and vim.fn.readfile(launches) or {}
end
local function wait_for(predicate, description)
    assert(vim.wait(5000, predicate, 10), description .. " (state " .. vim.inspect(output.status()) .. ")")
end
local matched = function(run) return run.kind == "test" end
local notifications = {}
local notify = vim.notify
vim.notify = function(msg) notifications[#notifications + 1] = msg end
local check = function()
    assert(output.status().phase == "idle")
    assert(output.start(argv("a"), fixture, false, nil, { kind = "test" }))
    wait_for(function() return #lines() == 1 end, "first process did not launch")
    local first = output.status().job
    assert(not output.start(argv("ignored"), fixture, false))
    vim.cmd.QtRunStatus()
    assert(notifications[#notifications]:find("运行中", 1, true))
    vim.cmd.QtRestart()
    wait_for(function() return #lines() == 2 and output.status().job ~= first end, "restart did not launch")
    assert(lines()[2] == "a")

    assert(output.replace(argv("obsolete"), fixture, false, nil, { match = matched, kind = "test" }))
    assert(output.replace(argv("fresh"), fixture, false, nil, { match = matched, kind = "test", owner = "latest" }))
    wait_for(function() return #lines() == 3 end, "replacement did not launch")
    assert(lines()[3] == "fresh" and output.status().owner == "latest")
    assert(not output.replace(argv("unrelated"), fixture, false, nil, { match = function() return false end }))

    assert(output.replace(argv("cancelled"), fixture, false, nil, { match = matched }))
    vim.cmd.QtStop()
    wait_for(function() return output.status().phase == "stopped" end, "QtStop did not await exit")
    assert(#lines() == 3, "QtStop relaunched a cancelled replacement")

    assert(output.start(argv("guard"), fixture, false))
    wait_for(function() return #lines() == 4 end, "guard setup failed")
    local allowed = true
    assert(output.replace(argv("late"), fixture, false, nil, { can_start = function() return allowed end }))
    allowed = false
    wait_for(function() return output.status().phase == "stopped" end, "guard did not settle")
    assert(#lines() == 4, "stale replacement launched")

    assert(output.start(argv("waiter"), fixture, false))
    wait_for(function() return #lines() == 5 end, "exit waiter setup failed")
    local settled
    assert(output.stop({ on_exit = function(status) settled = status.phase end }))
    wait_for(function() return settled == "stopped" end, "waiter did not receive actual acknowledged exit")
end
local ok, err = xpcall(check, debug.traceback)
output.stop({ quiet = true })
vim.wait(1000, function() return output.status().phase ~= "stopping" end)
vim.notify = notify
vim.fn.delete(fixture, "rf")
assert(ok, err)
print("Qt managed process lifecycle passed: real start/exit, stop, restart, coalescing, cancellation, ownership, exit guard")
