-- Inspect imports without loading project DLLs into Neovim.
return function(target, root, output, done)
    local join, uv = vim.fs.joinpath, vim.uv
    local dest = vim.fs.dirname(target.exe)
    local dirs, seen, queue = {}, {}, { { path = target.exe } }
    local function log(msg) output.append(nil, { msg, "" }) end
    local reader = vim.fn.exepath("llvm-readobj")
    if reader == "" then
        log("Cannot inspect third-party DLLs: llvm-readobj is missing from PATH.")
        return done(1)
    end
    -- Prefer project paths and local copies over unrelated tools on PATH.
    local inherited, fallback = {}, {}
    for dir in vim.env.PATH:gmatch("[^;]+") do
        inherited[vim.fs.normalize(dir):lower()] = true
    end
    local windows = vim.fs.normalize(vim.env.SystemRoot):lower()
    for dir in target.dirs:gmatch("[^;]+") do
        dir = vim.fs.normalize(dir)
        if dir:lower() == windows or vim.startswith(dir:lower(), windows .. "/") then
            -- System DLLs stay in Windows.
        elseif inherited[dir:lower()] then
            table.insert(fallback, dir)
        else
            if not dir:match("^%a:/") and not dir:match("^//") then dir = join(root, dir) end
            table.insert(dirs, dir)
            if dir:lower():match("/lib%d*$") then
                table.insert(dirs, join(vim.fs.dirname(dir), "bin"))
            end
        end
    end

    local failed, arch = false, nil
    local function warn(msg)
        failed = true
        log(msg)
    end
    local function enqueue(name, parent)
        local key = name:lower()
        if seen[key] or not key:match("%.dll$") or key:find("[/\\:]") then return end
        seen[key] = true
        if key:match("^api%-ms%-") or key:match("^ext%-ms%-")
            or key:match("^qt%d") or key:match("^vcruntime%d") or key:match("^msvcp%d")
            or uv.fs_stat(join(vim.env.SystemRoot, "System32", name)) then return end
        local dst = join(dest, name)
        local paths = {}
        if parent ~= target.exe then table.insert(paths, vim.fs.dirname(parent)) end
        vim.list_extend(paths, dirs)
        table.insert(paths, dest)
        vim.list_extend(paths, fallback)
        local candidates = {}
        for _, dir in ipairs(paths) do
            local file = join(dir, name)
            if uv.fs_stat(file) and not vim.tbl_contains(candidates, file) then
                table.insert(candidates, file)
            end
        end
        if #candidates == 0 then
            warn("Missing DLL: " .. name .. " required by " .. parent)
        else
            table.insert(queue, { path = table.remove(candidates, 1), dst = dst, alternatives = candidates })
        end
    end

    local function scan()
        local item = table.remove(queue, 1)
        if not item then return done(failed and 1 or 0) end
        vim.system({ reader, "--coff-imports", item.path }, { text = true, timeout = 15000 },
            vim.schedule_wrap(function(result)
                local cpu = (result.stdout or ""):match("\nArch: (%S+)")
                if result.code ~= 0 or not cpu or (arch and cpu ~= arch) then
                    if item.alternatives and #item.alternatives > 0 then
                        item.path = table.remove(item.alternatives, 1)
                        table.insert(queue, 1, item)
                    else
                        warn("Unreadable or incompatible binary: " .. item.path)
                    end
                    return scan()
                end
                arch = cpu
                if item.dst and vim.fs.normalize(item.path):lower() ~= vim.fs.normalize(item.dst):lower() then
                    local existing = uv.fs_lstat(item.dst)
                    local ok, err
                    if existing and existing.type ~= "file" then
                        err = "Refusing to overwrite non-file: " .. item.dst
                    else
                        ok, err = uv.fs_copyfile(item.path, item.dst)
                    end
                    if ok then log("Copied " .. item.path) else warn(tostring(err)) end
                end
                for name in result.stdout:gmatch("\n  Name: ([^\n]+)") do
                    enqueue(name, item.path)
                end
                scan()
            end))
    end
    scan()
end
