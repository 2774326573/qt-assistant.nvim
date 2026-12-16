-- nvim --headless -u tests/minimal_init.lua -n -i NONE -l tests/windows_gui.lua path/to/deployed.exe
-- Supply a standalone GUI fixture that shows a main window and waits for input.
if vim.fn.has("win32") == 0 then return end
local output = require("qt-assistant.core.run_output")
local exe = vim.fn.fnamemodify(assert(arg[1], "missing GUI fixture"), ":p")
assert(output.is_gui(exe), "expected a Windows GUI executable")
local function visible()
    local pid = assert(output.status().pid)
    local script = ([[
        $p = Get-Process -Id %d -ErrorAction Stop
        for ($i=0; $i -lt 50; $i++) {
            $p.Refresh()
            if ($p.HasExited) { exit 2 }
            if ($p.MainWindowHandle -ne 0) { exit 0 }
            Start-Sleep -Milliseconds 100
        }
        exit 1
    ]]):format(pid)
    local result = vim.system({"powershell.exe", "-NoProfile", "-Command", script}, {timeout=8000}):wait()
    assert(result.code == 0, "no visible main window for PID " .. pid)
    return pid
end
local ok, err = xpcall(function()
    assert(output.start({exe}, vim.fs.dirname(exe), true))
    local first = visible()
    assert(output.restart())
    assert(vim.wait(3000, function()
        local s = output.status()
        return s.phase == "running" and s.pid ~= first
    end))
    visible()
end, debug.traceback)
output.stop({quiet=true})
local stopped = vim.wait(3000, function() return output.status().phase == "stopped" end)
assert(ok, err)
assert(stopped)
print("Windows GUI start, restart and stop passed")
