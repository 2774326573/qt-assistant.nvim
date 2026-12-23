-- Only explicitly saved, machine-local profiles can override :QtBuild.
local M = {}
local fn = vim.fn
local win = fn.has("win32") == 1
local running = {}
M.systems = { "cmake", "xmake", "qmake", "script" }
M.modes = { "Debug", "Release", "RelWithDebInfo", "MinSizeRel" }
local modes = { Debug = "debug", Release = "release", RelWithDebInfo = "releasedbg", MinSizeRel = "minsizerel" }

function M.root()
    return vim.fs.normalize(require("qt-assistant.core.config").get().project_root or fn.getcwd())
end

function M.path(root)
    local key = vim.fs.normalize(root)
    return fn.stdpath("data") .. "/qt-assistant/profiles/" .. fn.sha256(win and key:lower() or key) .. ".json"
end

function M.new(root, name)
    local kind = require("qt-assistant.core.build_manager").detect_build_system(root) or "cmake"
    return { name = name, system = kind, mode = "Release", target = "", qt = "", generator = "",
        directory = "build/{name}/{mode}", script = "", args = "[]", env = "{}", program = "",
        cwd = "", adapter = "codelldb", toolchain = "", make = win and "nmake" or "make" }
end

function M.absolute(root, path)
    if path:match("^[/\\]") or path:match("^%a:[/\\]") then return path end
    return root .. "/" .. path
end

function M.validate(p)
    assert(type(p) == "table" and type(p.name) == "string" and vim.trim(p.name) ~= ""
        and p.name ~= "." and p.name ~= ".." and not p.name:find('[%c/\\:*?"<>|]'), "方案名称无效")
    assert(vim.tbl_contains(M.systems, p.system) and modes[p.mode], "构建系统或模式无效")
    for _, k in ipairs({"directory","target","qt","generator","script","args","env","program","cwd","adapter","toolchain","make"}) do
        assert(type(p[k]) == "string", "缺少字段 " .. k)
    end
    local args, env = vim.json.decode(p.args), vim.json.decode(p.env)
    assert(p.args:match("^%s*%[") and p.env:match("^%s*{"), "参数应为 JSON 数组，环境变量应为 JSON 对象")
    for _, a in ipairs(args) do assert(type(a) == "string", "参数必须是字符串") end
    for k,v in pairs(env) do
        assert(k:match("^[%a_][%w_]*$") and type(v) == "string", "环境变量应为名称和字符串值")
    end
    if p.system == "script" then assert(p.script ~= "", "请选择脚本") end
    if p.system == "qmake" then
        assert(p.mode == "Debug" or p.mode == "Release", "qmake 请选择 Debug 或 Release")
        assert(p.make ~= "", "请填写 make 工具")
    end
    if p.system ~= "script" then assert(p.directory ~= "", "构建目录不能为空") end
    return args, env
end

local function check(data)
    assert(data.version == 1 and type(data.items) == "table", "无法识别的方案文件")
    local names = {}
    for _, p in ipairs(data.items) do
        M.validate(p)
        assert(not names[p.name], "方案重名 " .. p.name)
        names[p.name] = true
    end
    assert(not data.default or names[data.default], "默认方案不存在")
    return data
end

function M.load(root)
    local file = M.path(root)
    if fn.filereadable(file) == 0 then return { version = 1, items = {} } end
    return check(vim.json.decode(table.concat(fn.readfile(file), "\n")))
end

function M.save(root, data)
    local file = M.path(root)
    local json = vim.json.encode(check(data))
    fn.mkdir(fn.fnamemodify(file, ":h"), "p", 448)
    local tmp = file .. "." .. fn.getpid() .. ".tmp"
    assert(fn.writefile({ json }, tmp) == 0, "写入失败")
    if fn.rename(tmp, file) ~= 0 then fn.delete(tmp); error("保存失败 " .. file) end
end

function M.plan(root, p)
    local args, env = M.validate(p)
    local function expand(s)
        return (s:gsub("{(%w+)}", { name = p.name, mode = modes[p.mode], root = root, target = p.target }))
    end
    local folder = M.absolute(root, expand(p.directory))
    local steps = {}
    local function step(argv, cwd)
        table.insert(steps, { argv = argv, cwd = cwd or root })
        return argv
    end
    for i,a in ipairs(args) do args[i] = expand(a) end
    if p.qt ~= "" then
        env.QTDIR = M.absolute(root, p.qt)
        env.PATH = env.QTDIR .. "/bin" .. (win and ";" or ":") .. (env.PATH or vim.env.PATH or "")
    end
    if p.system == "script" then
        local file = M.absolute(root, p.script)
        local ext = file:match("%.([^./]+)$")
        ext = ext and ext:lower()
        local cmd = { file }
        if ext == "ps1" then
            cmd = { win and "powershell.exe" or "pwsh", "-NoProfile" }
            if win then vim.list_extend(cmd, {"-ExecutionPolicy","RemoteSigned"}) end
            vim.list_extend(cmd, { "-File", file })
        elseif ext == "sh" then cmd = { "bash", file }
        elseif ext == "cmd" or ext == "bat" then
            assert(win and #args == 0 and not file:find('[&|<>^%%!"]'), "批处理仅支持 Windows 无参数安全路径")
            cmd = { "cmd.exe", "/d", "/c", file }
        end
        step(vim.list_extend(cmd, args))
    elseif p.system == "cmake" then
        local cfg = step({ "cmake", "-S", root, "-B", folder, "-DCMAKE_BUILD_TYPE=" .. p.mode })
        if p.generator ~= "" then vim.list_extend(cfg, { "-G", p.generator }) end
        if p.qt ~= "" then table.insert(cfg, "-DCMAKE_PREFIX_PATH=" .. env.QTDIR) end
        if p.toolchain ~= "" then table.insert(cfg, "-DCMAKE_TOOLCHAIN_FILE=" .. M.absolute(root,p.toolchain)) end
        vim.list_extend(cfg, args)
        local build = step({ "cmake", "--build", folder, "--config", p.mode })
        if p.target ~= "" then vim.list_extend(build, { "--target", p.target }) end
    elseif p.system == "xmake" then
        local cfg = step({ "xmake", "f", "-m", modes[p.mode], "-o", folder })
        if p.qt ~= "" then table.insert(cfg, "--qt=" .. env.QTDIR) end
        vim.list_extend(cfg, args)
        local build = step({ "xmake", "build" })
        if p.target ~= "" then table.insert(build, p.target) end
    else
        local pro = fn.glob(root .. "/*.pro", false, true)
        local file = p.target ~= "" and M.absolute(root,p.target) or (#pro == 1 and pro[1])
        assert(file, "请在目标中指定 .pro 文件")
        step(vim.list_extend({"qmake", file, "CONFIG+=" .. modes[p.mode]},args),folder)
        step({p.make},folder)
    end
    return steps, env
end

function M.build(root, p)
    local ok, steps, env = pcall(M.plan,root,p)
    if not ok then return vim.notify(steps,vim.log.levels.ERROR) end
    if running[root] then return vim.notify("当前项目正在构建") end
    running[root] = true
    local output = {}
    local function finish(msg)
        running[root] = nil
        vim.fn.setqflist({}, "r", { title = p.name, lines = output })
        if msg then
            vim.notify(msg,vim.log.levels.ERROR)
            vim.cmd("copen")
        else vim.notify(p.name .. " 构建完成，:copen 查看输出") end
    end
    local function next_step(i)
        local s = steps[i]
        if not s then return finish() end
        table.insert(output, "$ " .. vim.json.encode(s.argv))
        local function collect(_, lines)
            for _, line in ipairs(lines) do if line ~= "" then table.insert(output,line) end end
        end
        local started, id = pcall(function()
            if s.cwd ~= root then fn.mkdir(s.cwd,"p") end
            return fn.jobstart(s.argv, { cwd=s.cwd, env=env, on_stdout=collect, on_stderr=collect,
                on_exit=vim.schedule_wrap(function(_,code)
                    if code ~= 0 then return finish("构建失败，退出码 " .. code) end
                    next_step(i+1)
                end) })
        end)
        if not started or id <= 0 then return finish("无法启动 " .. s.argv[1] .. " " .. tostring(id)) end
        running[root] = id
        vim.notify("正在构建 " .. p.name .. " (" .. i .. "/" .. #steps .. ")")
    end
    next_step(1)
end

function M.default_build(root, mode)
    if fn.filereadable(M.path(root)) == 0 then return false end
    local ok,data = pcall(M.load,root)
    if not ok then vim.notify(data,vim.log.levels.ERROR); return true end
    for _, p in ipairs(data.items) do
        if data.default == p.name then
            if mode then p.mode = require("qt-assistant.core.build_mode").normalize(mode) or mode end
            M.build(root,p)
            return true
        end
    end
    return false
end

return M
