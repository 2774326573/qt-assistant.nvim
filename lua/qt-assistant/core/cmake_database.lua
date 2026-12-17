-- CMake's Visual Studio generator has no native compilation database.
-- Request the configured target model without switching generators or caches.
local M = {}
local join, uv = vim.fs.joinpath, vim.uv

function M.prepare(build)
    local dir = join(build, ".cmake/api/v1/query/client-qt-assistant")
    vim.fn.mkdir(dir, "p")
    for _, name in ipairs({"codemodel-v2", "toolchains-v1"}) do
        local path = join(dir, name)
        if not uv.fs_lstat(path) then assert(vim.fn.writefile({}, path) == 0) end
    end
end

local function quote(value)
    return '"' .. value:gsub('"', '\\"') .. '"'
end

local function from_model(root, build, mode)
    local dir = join(build, ".cmake/api/v1/reply")
    local function load(name)
        return vim.json.decode(table.concat(vim.fn.readfile(join(dir, name)), "\n"))
    end
    local index
    for name in vim.fs.dir(dir) do
        if name:match("^index%-.+%.json$") and (not index or name > index) then index = name end
    end
    assert(index, "CMake File API reply missing")
    local reply = load(index).reply["client-qt-assistant"]
    local model = load(reply["codemodel-v2"].jsonFile)
    local tools = {}
    local chains = reply["toolchains-v1"]
    if chains and chains.jsonFile then
        for _, tc in ipairs(load(chains.jsonFile).toolchains) do
            tools[tc.language] = tc.compiler.path
        end
    end
    local config
    for _, c in ipairs(model.configurations) do
        if c.name:lower() == mode:lower() or #model.configurations == 1 then config = c end
    end
    assert(config, "CMake configuration missing: " .. mode)
    local entries = {}
    local function absolute(path)
        if path:match("^%a:[/\\]") or path:match("^[/\\]") then return path end
        return join(root, path)
    end
    for _, ref in ipairs(config.targets) do
        local target = load(ref.jsonFile)
        for _, group in ipairs(target.compileGroups or {}) do
            if group.language == "C" or group.language == "CXX" then
                local cmd = {quote(tools[group.language] or "cl.exe")}
                for _, part in ipairs(group.compileCommandFragments or {}) do
                    table.insert(cmd, part.fragment)
                end
                for _, def in ipairs(group.defines or {}) do table.insert(cmd, "-D" .. quote(def.define)) end
                for _, inc in ipairs(group.includes or {}) do table.insert(cmd, "-I" .. quote(inc.path)) end
                local flags = table.concat(cmd, " ")
                for _, n in ipairs(group.sourceIndexes) do
                    local path = absolute(target.sources[n+1].path)
                    table.insert(entries, {
                        directory = join(build, target.paths.build), file = path,
                        command = flags .. " -c " .. quote(path),
                    })
                end
            end
        end
    end
    assert(#entries > 0, "No C/C++ sources in CMake model")
    return vim.json.encode(entries)
end

function M.publish(root, build, mode)
    local native = join(build,"compile_commands.json")
    local dest = join(root,"compile_commands.json")
    local generator
    for _, line in ipairs(vim.fn.readfile(join(build,"CMakeCache.txt"))) do
        generator = line:match("^CMAKE_GENERATOR:INTERNAL=(.+)")
        if generator then break end
    end
    local use_native = generator and (generator:match("Ninja") or generator:match("Makefiles"))
        and vim.fn.getfsize(native) > 2
    local existing = uv.fs_lstat(dest)
    if existing and existing.type ~= "file" then
        if use_native and uv.fs_realpath(dest) == uv.fs_realpath(native) then return end
        error("保留已有链接，请检查 " .. dest)
    end
    local data
    if not use_native then data = from_model(root, build, mode) end
    local tmp = dest .. ".tmp." .. uv.os_getpid()
    local ok, err = pcall(function()
        if use_native then
            assert(uv.fs_copyfile(native, tmp))
        else
            assert(vim.fn.writefile({data}, tmp) == 0)
        end
        assert(uv.fs_rename(tmp, dest))
    end)
    if not ok then uv.fs_unlink(tmp); error(err) end
end

return M
