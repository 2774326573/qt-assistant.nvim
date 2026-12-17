-- One manifest, with a delimited block in each available root build script.
local M = {}
local uv, join = vim.uv, vim.fs.joinpath
local layout = require("qt-assistant.core.project_layout")
local manifest = "third_party/dependencies.json"
local kinds = { package = true, header = true, static = true, shared = true, binary = true, native = true }
local function read(file)
    local f = assert(io.open(file, "rb"))
    local text = f:read("*a")
    f:close()
    return text
end
local function exists(path)
    return vim.fn.filereadable(path) == 1
end
local function check_name(s, target)
    assert(
        type(s) == "string" and s:match(target and "^[%w_][%w_.+:%-]*$" or "^[%w_][%w_.+%-]*$"),
        "无效名称 " .. tostring(s)
    )
    return s
end
local function safe(s)
    assert(
        type(s) == "string" and s ~= "" and not s:find('[%c"$;*?<>|]'),
        "不支持的路径 " .. tostring(s)
    )
    return s
end
local function folder(root, e)
    local path = safe(e.path):gsub("\\", "/")
    if vim.startswith(path, "third_party/") then
        assert(path == "third_party/" .. e.name, "无效的项目内路径")
        return join(root, path), path
    end
    assert(path:match("^/") or path:match("^%a:/"), "外部库请使用绝对路径")
    return path, path
end
local function directory(path)
    return vim.fn.isdirectory(path) == 1
end
local function filelist(dir, recursive)
    local out = {}
    for path, typ in
        vim.fs.dir(dir, {
            depth = recursive and 32 or 1,
            skip = function(p)
                local n = vim.fs.basename(p):lower()
                return not (n == ".git" or n == ".xmake" or n == "build" or n == "out" or n == ".cache")
            end,
        })
    do
        if typ == "file" then
            out[#out + 1] = path
        end
        assert(#out < 20000, "库文件超过扫描限制")
    end
    table.sort(out)
    return out
end
local function sources(dir)
    local nested = directory(join(dir, "src"))
    local names = {}
    for _, file in ipairs(filelist(nested and join(dir, "src") or dir, nested)) do
        local ext = file:match("%.([%w]+)$")
        if ext and ({ cpp = true, cxx = true, cc = true, c = true })[ext] then
            names[#names + 1] = safe((nested and "src/" or "") .. file)
        end
    end
    assert(#names > 0, "未找到 src/ 或根目录下的 C/C++ 源码")
    return names
end

function M.load(root)
    local file = join(root, manifest)
    if not uv.fs_lstat(file) then
        return {}
    end
    local buf = vim.fn.bufnr(file)
    assert(buf < 0 or not vim.bo[buf].modified, "请先保存 " .. file)
    local data = vim.json.decode(read(file))
    assert(
        type(data) == "table" and data.version == 1 and vim.islist(data.dependencies),
        "依赖清单格式错误"
    )
    return data.dependencies
end

local function render(root, entries)
    assert(vim.islist(entries), "依赖必须是列表")
    local cm, xm, seen, targets, copies = {}, {}, {}, {}, {}
    local c_enabled = false
    local function c(fmt, ...)
        cm[#cm + 1] = fmt:format(...)
    end
    local function x(fmt, ...)
        xm[#xm + 1] = fmt:format(...)
    end
    local has_c, has_x = exists(join(root, "CMakeLists.txt")), exists(join(root, "xmake.lua"))
    assert(has_c or has_x, "缺少根构建脚本")
    for _, name in ipairs(layout.modules(root)) do
        local dir = layout.target_dir(root, name)
        targets[name] = { c = exists(join(dir, "CMakeLists.txt")), x = exists(join(dir, "xmake.lua")) }
    end
    for _, e in ipairs(entries) do
        local name = check_name(e.name)
        assert(name:lower() ~= "dependencies.json", "清单文件名不能作为库名")
        assert(not seen[name:lower()] and not targets[name], "重复的库名或目标名 " .. name)
        seen[name:lower()] = true
        assert(kinds[e.kind], "未知库类型 " .. tostring(e.kind))
        assert(vim.islist(e.targets) and #e.targets > 0, "未选择目标 " .. name)
        local kind, ct, xt = e.kind, name, name
        local inc, lib, dll
        if kind == "package" then
            ct = check_name(e.cmake_target or name .. "::" .. name, true)
            xt = check_name(e.xmake_package or name)
            c("find_package(%s CONFIG REQUIRED)", name)
            x("add_requires(%q)", xt)
        else
            local disk, path = folder(root, e)
            assert(directory(disk), "缺少目录 " .. disk)
            local cp = path:match("^third_party/") and "${CMAKE_CURRENT_SOURCE_DIR}/" .. path or path
            local include = directory(join(disk, "include")) and "/include" or ""
            inc = path .. include
            if kind == "header" then
                local header = false
                for file, typ in vim.fs.dir(disk .. include, { depth = 16 }) do
                    if typ == "file" and (file:match("%.h[%w]*$") or file:match("%.inc$")) then
                        header = true
                        break
                    end
                end
                assert(header, "缺少头文件 " .. disk .. include)
            end
            if kind == "binary" then
                lib = safe(e.lib)
                assert(lib:match("^lib/[^/\\]+%.lib$") and exists(join(disk, lib)), "缺少导入库 " .. lib)
                if e.dll and e.dll ~= "" then
                    dll = safe(e.dll)
                    assert(dll:match("^bin/[^/\\]+%.dll$") and exists(join(disk, dll)), "缺少 DLL " .. dll)
                end
                c("add_library(%s UNKNOWN IMPORTED)", name)
                c(
                    'set_target_properties(%s PROPERTIES IMPORTED_LOCATION "%s/%s" INTERFACE_INCLUDE_DIRECTORIES "%s")',
                    name,
                    cp,
                    lib,
                    cp .. include
                )
            elseif kind == "header" then
                c("add_library(%s INTERFACE)", name)
                c('target_include_directories(%s INTERFACE "%s")', name, cp .. include)
            else
                local nc = kind == "native" and exists(join(disk, "CMakeLists.txt"))
                local nx = kind == "native" and exists(join(disk, "xmake.lua"))
                if kind == "native" then
                    assert(nc or nx, "未找到原生构建脚本")
                    ct = check_name(e.cmake_target or name, true)
                    xt = check_name(e.xmake_target or name)
                end
                if nc then
                    c('add_subdirectory("%s" "third_party/%s")', cp, name)
                end
                if nx then
                    x("includes(%q)", path .. "/xmake.lua")
                end
                if (has_c and not nc) or (has_x and not nx) then
                    assert(
                        kind ~= "native" or e.fallback == "static",
                        "缺少另一套原生脚本，请明确允许静态编译或补齐脚本"
                    )
                    local files = sources(disk)
                    local build = kind == "shared" and "shared" or "static"
                    if not nc then
                        ct = name
                        if not c_enabled and vim.iter(files):any(function(f) return f:match("%.c$") end) then
                            c("enable_language(C)")
                            c_enabled = true
                        end
                        c("add_library(%s %s", name, build:upper())
                        for _, f in ipairs(files) do
                            c('    "%s/%s"', cp, f)
                        end
                        c(")")
                        c('target_include_directories(%s PUBLIC "%s")', name, cp .. include)
                        if build == "shared" then
                            c(
                                'set_target_properties(%s PROPERTIES WINDOWS_EXPORT_ALL_SYMBOLS ON RUNTIME_OUTPUT_DIRECTORY "${CMAKE_BINARY_DIR}/bin")',
                                name
                            )
                            c("install(TARGETS %s RUNTIME DESTINATION bin)", name)
                        end
                    end
                    if not nx then
                        xt = name
                        x("target(%q)", name)
                        x("    set_kind(%q)", build)
                        if build == "shared" then
                            x('    add_rules("utils.symbols.export_all")')
                        end
                        x("    add_includedirs(%q, {public=true})", inc)
                        for _, f in ipairs(files) do
                            x("    add_files(%q)", path .. "/" .. f)
                        end
                        x("target_end()")
                    end
                end
            end
        end
        local used = {}
        for _, t in ipairs(e.targets) do
            check_name(t)
            assert(targets[t] and not used[t], "目标不存在或重复 " .. t)
            used[t] = true
            assert(not has_c or targets[t].c, "目标缺少 CMake 配置 " .. t)
            assert(not has_x or targets[t].x, "目标缺少 XMake 配置 " .. t)
            c("target_link_libraries(%s PRIVATE %s)", t, ct)
            x("target(%q)", t)
            if kind == "package" then
                x("    add_packages(%q)", xt)
            elseif kind == "header" or kind == "binary" then
                x("    add_includedirs(%q)", inc)
                if lib then
                    local _, path = folder(root, e)
                    x("    add_linkdirs(%q)", path .. "/lib")
                    x("    add_links(%q)", lib:sub(5, -5))
                    if dll then
                        local cp = path:match("^third_party/") and "${CMAKE_CURRENT_SOURCE_DIR}/" .. path
                            or path
                        c(
                            'add_custom_target(qta_copy_%s_%s ALL COMMAND "${CMAKE_COMMAND}" -E copy_if_different "%s/%s" "$<TARGET_FILE_DIR:%s>" DEPENDS %s VERBATIM)',
                            name,
                            t,
                            cp,
                            dll,
                            t,
                            t
                        )
                        c('install(FILES "%s/%s" DESTINATION bin)', cp, dll)
                        x('    add_runenvs("PATH", path.absolute(%q))', path .. "/bin")
                        copies[t] = copies[t] or {}
                        local src = path .. "/" .. dll
                        local expr = ("%q"):format(src)
                        if path:match("^third_party/") then
                            expr = "path.join(os.projectdir(), " .. expr .. ")"
                        end
                        table.insert(copies[t], expr)
                    end
                end
            else
                x("    add_deps(%q)", xt)
            end
            x("target_end()")
        end
    end
    for _, t in ipairs(vim.fn.sort(vim.tbl_keys(copies))) do
        x("rule(%q)", "qtassistant.copy." .. t)
        x("    after_build(function(t)")
        for _, expr in ipairs(copies[t]) do
            x("        os.cp(%s, t:targetdir())", expr)
        end
        x("    end)")
        x("rule_end()")
        x("target(%q)", t)
        x("    add_rules(%q)", "qtassistant.copy." .. t)
        x("target_end()")
    end
    return cm, xm
end

local function patch(path, lines, prefix)
    local text = read(path)
    local nl = text:find("\r\n", 1, true) and "\r\n" or "\n"
    local start = prefix .. " BEGIN QtAssistant dependencies"
    local finish = prefix .. " END QtAssistant dependencies"
    local a = text:find(start, 1, true)
    local b = text:find(finish, 1, true)
    if a or b then
        assert(
            a and b and a < b and not text:find(start, a + 1, true) and not text:find(finish, b + 1, true),
            "依赖标记损坏 " .. path
        )
        assert(
            (a == 1 or text:sub(a - 1, a - 1) == "\n") and text:sub(b - 1, b - 1) == "\n",
            "依赖标记位置错误"
        )
        local tail = text:sub(b + #finish)
        assert(tail == "" or tail:match("^\r?\n"), "依赖标记行含其他内容")
        text = text:sub(1, a - 1) .. tail:gsub("^\r?\n", "")
    end
    if #lines == 0 then
        return text
    end
    if text ~= "" and text:sub(-1) ~= "\n" then
        text = text .. nl
    end
    return text .. start .. nl .. table.concat(lines, nl) .. nl .. finish .. nl
end

local function changes(root, entries)
    local cm, xm = render(root, entries)
    local result = {}
    for _, v in ipairs({ { "CMakeLists.txt", cm, "#" }, { "xmake.lua", xm, "--" } }) do
        local path = join(root, v[1])
        if exists(path) then
            result[path] = patch(path, v[2], v[3])
        end
    end
    return result
end

-- Stage every edit before replacing anything. Restore earlier files on a failed rename.
local function commit(files)
    local batch = {}
    local ok, err = pcall(function()
        for _, path in ipairs(vim.tbl_keys(files)) do
            local stat = uv.fs_lstat(path)
            assert(not stat or stat.type == "file", "保留链接或特殊文件 " .. path)
            local b = vim.fn.bufnr(path)
            assert(b < 0 or not vim.bo[b].modified, "请先保存 " .. path)
            local old = stat and read(path)
            if files[path] ~= old then
                local fd, tmp = uv.fs_mkstemp(path .. ".XXXXXX")
                assert(fd, tmp)
                local entry = { path = path, tmp = tmp, old = old }
                table.insert(batch, entry)
                local n, why = uv.fs_write(fd, files[path], 0)
                uv.fs_close(fd)
                assert(n == #files[path], why or "写入失败")
                if stat then
                    assert(uv.fs_chmod(tmp, stat.mode))
                end
            end
        end
        for _, v in ipairs(batch) do
            assert(
                (v.old and read(v.path) == v.old) or (not v.old and not uv.fs_lstat(v.path)),
                "配置已在外部改变，请重试"
            )
            assert(uv.fs_rename(v.tmp, v.path))
            v.done = true
        end
    end)
    for _, v in ipairs(batch) do
        if not v.done then
            uv.fs_unlink(v.tmp)
        elseif not ok then
            if v.old then
                local f = assert(io.open(v.path, "wb"))
                f:write(v.old)
                f:close()
            else
                uv.fs_unlink(v.path)
            end
        end
        local b = vim.fn.bufnr(v.path)
        if b >= 0 and vim.api.nvim_buf_is_loaded(b) then
            pcall(vim.cmd, "checktime " .. b)
        end
    end
    if not ok then
        error(err)
    end
end

function M.sync(root, entries)
    local list = entries or M.load(root)
    local files = changes(root, list)
    if entries then
        local dir = join(root, "third_party")
        local stat = uv.fs_lstat(dir)
        assert(not stat or stat.type == "directory", "third_party 必须是普通目录")
        vim.fn.mkdir(dir, "p")
        local json = { '{"version":1,"dependencies":[' }
        for i, e in ipairs(entries) do
            local fields = {}
            for _, k in ipairs(vim.fn.sort(vim.tbl_keys(e))) do
                table.insert(fields, vim.json.encode(k) .. ":" .. vim.json.encode(e[k]))
            end
            table.insert(json, "  {" .. table.concat(fields, ",") .. "}" .. (i < #entries and "," or ""))
        end
        files[join(root, manifest)] = table.concat(json, "\n") .. "\n]}\n"
    end
    commit(files)
end

function M.doctor(root)
    local list = M.load(root)
    local issues = {}
    local ok, planned = pcall(changes, root, list)
    if ok then
        for path, text in pairs(planned) do
            if text ~= read(path) then
                table.insert(issues, "需要同步 " .. path)
            end
        end
        return issues
    end
    for _, e in ipairs(list) do
        local ok, err = pcall(render, root, { e })
        if not ok then
            table.insert(issues, tostring(err))
        end
    end
    if #issues == 0 then
        issues[1] = tostring(planned)
    end
    return issues
end

function M.add(root, entry, copy)
    local list = M.load(root)
    table.insert(list, entry)
    if not copy then
        return M.sync(root, list)
    end
    render(root, list)
    local src = assert(uv.fs_realpath(entry.path))
    local dest = join(root, "third_party", entry.name)
    local parent = vim.fs.dirname(dest)
    assert(not uv.fs_lstat(dest), "目标已存在 " .. dest)
    assert(
        not uv.fs_lstat(parent) or uv.fs_lstat(parent).type == "directory",
        "不允许复制到目录链接"
    )
    assert(
        not vim.fs.relpath(src, assert(uv.fs_realpath(root))) and not vim.fs.relpath(src, dest),
        "不能复制包含工程的目录"
    )
    local paths = filelist(src, true)
    assert(#paths > 0, "没有可复制的文件")
    vim.fn.mkdir(parent, "p")
    local tmp = assert(uv.fs_mkdtemp(join(parent, ".import-XXXXXX")))
    local moved = false
    local ok, err = pcall(function()
        for _, rel in ipairs(paths) do
            local file = join(tmp, rel)
            vim.fn.mkdir(vim.fs.dirname(file), "p")
            assert(uv.fs_copyfile(join(src, rel), file, { excl = true }))
        end
        assert(not uv.fs_lstat(dest), "目录已存在")
        assert(uv.fs_rename(tmp, dest))
        moved = true
        entry.path = "third_party/" .. entry.name
        M.sync(root, list)
    end)
    if not ok then
        vim.fn.delete(moved and dest or tmp, "rf")
        error(err)
    end
end

function M.remove(root, name)
    local list = M.load(root)
    for i, e in ipairs(list) do
        if e.name == name then
            table.remove(list, i)
            return M.sync(root, list)
        end
    end
    error("未登记 " .. name)
end

local function run(fn)
    local ok, err = pcall(fn)
    if not ok then
        vim.notify(tostring(err), vim.log.levels.ERROR)
    end
end
local function root_dir()
    return layout.project_root(require("qt-assistant.core.config").get().project_root)
end
local function updated()
    vim.notify("依赖已同步。下次 :QtBuild 会更新补全数据库并部署运行库。")
end

function M.command(action)
    local root = root_dir()
    run(function()
        local list = M.load(root)
        if action == "sync" then
            assert(exists(join(root, manifest)), "尚未创建依赖清单")
            M.sync(root)
            return updated()
        end
        if #list == 0 then
            return vim.notify("尚未登记依赖，请使用 :QtAddThirdParty")
        end
        if action == "doctor" then
            local issues = M.doctor(root)
            if #issues == 0 then
                return vim.notify(
                    "依赖路径和脚本一致。包和链接兼容性需通过构建验证。"
                )
            end
            return vim.notify(table.concat(issues, "\n"), vim.log.levels.WARN)
        end
        vim.ui.select(list, {
            prompt = action == "remove" and "选择移除的依赖" or "第三方依赖",
            format_item = function(e)
                return e.name .. " · " .. e.kind .. " → " .. table.concat(e.targets, ", ")
            end,
        }, function(e)
            if not e then
                return
            end
            if action == "list" then
                return vim.notify(vim.inspect(e))
            end
            vim.ui.select({ "移除配置，保留文件", "取消" }, { prompt = e.name }, function(_, i)
                if i == 1 then
                    run(function()
                        M.remove(root, e.name)
                        updated()
                    end)
                end
            end)
        end)
    end)
end

-- A coroutine keeps the wizard linear, including cancellation at every prompt.
function M.wizard(root)
    local thread
    local function resume(value)
        local ok, err = coroutine.resume(thread, value)
        if not ok then
            vim.notify(tostring(err), vim.log.levels.ERROR)
        end
    end
    local function ask(opts, items)
        local function reply(value)
            if value ~= nil then
                vim.schedule(function()
                    resume(value)
                end)
            end
        end
        if items then
            vim.ui.select(items, opts, reply)
        else
            vim.ui.input(opts, reply)
        end
        return coroutine.yield()
    end
    local function pick(prompt, items)
        return ask({ prompt = prompt }, items)
    end
    local function input(prompt, default)
        return vim.trim(ask({ prompt = prompt, default = default }))
    end
    thread = coroutine.create(function()
        local kinds_ui = { "包管理器", "本地源码", "预编译库 (.lib / .dll)", "纯头文件" }
        local source = pick("1/5 第三方库来源", kinds_ui)
        local e = { targets = {} }
        local copy = false
        if source == kinds_ui[1] then
            e.kind = "package"
            e.name = check_name(input("2/5 CMake 包名，例如 fmt"))
            e.cmake_target = input("3/5 CMake 导入目标", e.name .. "::" .. e.name)
            e.xmake_package = input("3/5 XMake 包名", e.name:lower())
        else
            local path = ask({ prompt = "2/5 库根目录", completion = "dir", default = root
                .. "/third_party/" })
            assert(vim.trim(path) ~= "", "库目录不能为空")
            e.path = vim.fs.normalize(vim.fn.fnamemodify(path, ":p")):gsub("/$", "")
            assert(directory(e.path), "无效的库目录")
            e.name = check_name(input("2/5 库名称", vim.fs.basename(e.path)))
            if e.path == join(root, "third_party", e.name) then
                e.path = "third_party/" .. e.name
            else
                copy = pick("3/5 引入方式", { "引用原目录", "复制到 third_party/" })
                    == "复制到 third_party/"
            end
            local disk = folder(root, e)
            if source == kinds_ui[2] then
                local cm = exists(join(disk, "CMakeLists.txt"))
                local xm = exists(join(disk, "xmake.lua"))
                local options = { "静态库", "动态库" }
                if cm or xm then
                    table.insert(options, 1, "使用原生构建脚本")
                end
                local kind = pick("4/5 源码编译方式", options)
                e.kind = kind == "静态库" and "static" or kind == "动态库" and "shared" or "native"
                if e.kind == "native" then
                    if cm then
                        e.cmake_target = input("CMake 目标名", e.name)
                    end
                    if xm then
                        e.xmake_target = input("XMake 目标名", e.name)
                    end
                    if
                        (not cm and exists(join(root, "CMakeLists.txt")))
                        or (not xm and exists(join(root, "xmake.lua")))
                    then
                        if
                            pick(
                                "缺少另一套构建脚本",
                                { "另一套按普通静态库编译", "取消" }
                            ) == "取消"
                        then
                            return
                        end
                        e.fallback = "static"
                    end
                end
            elseif source == kinds_ui[3] then
                e.kind = "binary"
                local function options(folder, ext)
                    local out = {}
                    local dir = join(disk, folder)
                    if directory(dir) then
                        for _, f in ipairs(filelist(dir)) do
                            if f:sub(-4) == ext then
                                table.insert(out, folder .. "/" .. f)
                            end
                        end
                    end
                    return out
                end
                local libs = options("lib", ".lib")
                assert(#libs > 0, "lib/ 下没有 .lib")
                e.lib = pick("4/5 选择链接库", libs)
                local dlls = options("bin", ".dll")
                if #dlls > 0 then
                    table.insert(dlls, "无需 DLL")
                    local dll = pick("4/5 选择运行库", dlls)
                    if dll ~= "无需 DLL" then
                        e.dll = dll
                    end
                end
            else
                e.kind = "header"
            end
        end
        local targets = layout.modules(root)
        assert(#targets > 0, "没有可用目标")
        if #targets == 1 then
            e.targets = targets
        else
            local choices = vim.deepcopy(targets)
            while #choices > 0 do
                local target = pick("5/5 使用目标 · 已选 " .. table.concat(e.targets, ", "), choices)
                if target == "完成选择" then
                    break
                end
                table.insert(e.targets, target)
                table.remove(choices, vim.fn.index(choices, target) + 1)
                if #choices == 0 or (#choices == 1 and choices[1] == "完成选择") then
                    break
                end
                if choices[1] ~= "完成选择" then
                    table.insert(choices, 1, "完成选择")
                end
            end
        end
        render(root, { e })
        local mode = layout.has_both(root) and "CMake + XMake" or layout.backend(root)
        local summary = ("%s · %s → %s · %s · %s"):format(
            e.name,
            e.kind,
            table.concat(e.targets, ", "),
            mode,
            copy and ("复制到 third_party/" .. e.name) or e.path or e.cmake_target
        )
        if e.kind == "static" or e.kind == "shared" then
            summary = summary .. " · " .. #sources(folder(root, e)) .. " 个源文件"
        end
        if pick(summary, { "确认添加", "取消" }) ~= "确认添加" then
            return
        end
        M.add(root, e, copy)
        updated()
    end)
    resume()
end

return M
