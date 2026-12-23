-- Xmake 中文 API 文档：89 个 os.* 操作系统与进程脚本库函数
return {
  ["os.addenv"] = {
    sig = "os.addenv(name: string, value: string, ...) → boolean",
    desc = "向指定环境变量头部追加一个或多个值（自动按系统路径分隔符拼接）。",
    params = {
      "name   string  环境变量名，如 'PATH'、'LD_LIBRARY_PATH'。",
      "value  string  追加的值，可传入多个。",
    },
    example = 'os.addenv("PATH", "/opt/tools/bin")',
    notes = {
      "仅对当前 Xmake 进程及子进程有效；覆盖旧值请用 os.setenv。",
    },
  },
  ["os.addenvp"] = {
    sig = "os.addenvp(name: string, values: string|string[], sep?: string) → boolean",
    desc = "使用自定义分隔符向环境变量追加路径或列表值。",
    params = {
      "name    string           环境变量名。",
      "values  string|string[]  待追加的值或数组。",
      "sep     string?          自定义分隔符，默认为当前平台 path.envsep()。",
    },
    example = 'os.addenvp("MY_FLAGS", {"-Wall", "-O2"}, " ")',
    notes = {
      "适合非标准分隔符（如空格或逗号分隔）的环境变量拼接。",
    },
  },
  ["os.addenvs"] = {
    sig = "os.addenvs(envs: table<string, string>) → table",
    desc = "批量将字典中的所有环境变量追加合并到当前进程环境，返回旧环境快照。",
    params = {
      "envs  table  {NAME = 'value'} 形式的环境变量表。",
    },
    example = 'local old = os.addenvs({PATH = "/opt/bin"})\n-- 执行任务后恢复\nos.setenvs(old)',
    notes = {
      "返回修改前的环境表，常与 os.setenvs(old) 成对用于临时切换环境。",
    },
  },
  ["os.arch"] = {
    sig = "os.arch() → string",
    desc = "返回运行 Xmake 的宿主机 CPU 架构（如 x64、arm64、x86_64）。",
    params = {
      "返回  string  宿主机架构名。",
    },
    example = 'print("host arch:", os.arch())',
    notes = {
      "交叉编译时不同于目标架构 target:arch() / get_config(\"arch\")。",
    },
  },
  ["os.args"] = {
    sig = "os.args(argv: string|string[], opt?: table) → string",
    desc = "将参数数组安全转义并拼接为单条命令行字符串。",
    params = {
      "argv  string|string[]  参数列表或单个参数。",
      "opt   table?           可选 {escape = true, shell = ...}。",
    },
    example = 'local cmd = os.args({"cmake", "-S", "my dir", "-B", "build"})',
    notes = {
      "自动处理包含空格、引号或反斜杠的参数；逆操作为 os.argv。",
    },
  },
  ["os.argv"] = {
    sig = "os.argv(cmd: string, opt?: table) → string[]",
    desc = "将命令行字符串按引号与转义规则拆分为参数数组。",
    params = {
      "cmd  string  命令行字符串。",
      "opt  table?  可选 {splitonly = true}。",
    },
    example = 'local argv = os.argv(\'gcc -DNAME="my app" main.c\')',
    notes = {
      "常用于把环境变量（如 CFLAGS）拆成数组再传给 os.runv。",
    },
  },
  ["os.atexit"] = {
    sig = "os.atexit(on_exit: fun(ok: boolean, errors?: string)) → nil",
    desc = "注册 Xmake 进程退出前自动执行的清理回调函数。",
    params = {
      "on_exit  function  接收 (ok, errors) 状态参数。",
    },
    example = 'os.atexit(function(ok)\n    os.tryrm(tmp_lock)\nend)',
    notes = {
      "无论正常结束还是异常退出都会触发，适合释放临时资源。",
    },
  },
  ["os.cd"] = {
    sig = "os.cd(dir: string) → string",
    desc = "切换当前工作目录，并返回切换前的旧工作目录路径。",
    params = {
      "dir  string  目标目录路径，传 '-' 可切回上一次目录。",
    },
    example = 'local oldir = os.cd("build")\n-- 执行操作\nos.cd(oldir)',
    notes = {
      "建议始终保存返回值并在 finally 或结束时切回，避免影响后续脚本相对路径。",
    },
  },
  ["os.cp"] = {
    sig = "os.cp(srcpath: string, dstpath: string, opt?: table) → nil",
    desc = "复制文件或目录（支持通配符与 () 保留目录结构），失败时抛出异常。",
    params = {
      "srcpath  string  源路径或通配模式（如 'assets/(**.png)'）。",
      "dstpath  string  目标文件或目录路径。",
      "opt      table?  可选 {rootdir, symlink, async, copy_if_different}。",
    },
    example = 'os.cp("assets/icon.png", target:targetdir())\nos.cp("include/(**.h)", distdir, {copy_if_different = true})',
    notes = {
      "可能覆盖已有目标文件；允许静默失败请用 os.trycp，输出日志请用 os.vcp。",
    },
  },
  ["os.cpuinfo"] = {
    sig = "os.cpuinfo(name?: string) → any",
    desc = "查询宿主机 CPU 信息（核心数、型号、架构特性等）。",
    params = {
      "name  string?  字段名如 'ncpu'、'march'、'model_name'；省略返回完整表。",
    },
    example = 'local jobs = os.cpuinfo("ncpu")',
    notes = {
      "计算并行任务数可直接用 os.default_njob()。",
    },
  },
  ["os.curdir"] = {
    sig = "os.curdir() → string",
    desc = "返回当前工作目录的绝对路径。",
    params = {
      "返回  string  当前工作目录路径。",
    },
    example = 'print("cwd:", os.curdir())',
    notes = {
      "会随 os.cd() 改变；项目根目录请用 os.projectdir()。",
    },
  },
  ["os.date"] = {
    sig = "os.date(fmt?: string, time?: integer) → string|table",
    desc = "按指定格式返回日期时间字符串，或传 '*t' 返回日期字段表。",
    params = {
      "fmt   string?   格式串如 '%Y-%m-%d %H:%M:%S' 或 '*t'。",
      "time  integer?  可选 Unix 时间戳，默认为当前时间。",
    },
    example = 'local stamp = os.date("%Y%m%d_%H%M%S")',
    notes = {
      "遵循标准 C strftime 格式化规则；前加 '!' 返回 UTC 时间。",
    },
  },
  ["os.default_njob"] = {
    sig = "os.default_njob() → integer",
    desc = "返回 Xmake 根据宿主机 CPU 核心数推荐的默认并行任务数。",
    params = {
      "返回  integer  推荐并发作业数。",
    },
    example = 'local njob = os.default_njob()',
    notes = {
      "比直接用 ncpu 更适合作为第三方构建工具（make -j / ninja -j）的并发参数。",
    },
  },
  ["os.dirs"] = {
    sig = "os.dirs(pattern: string, opt?: table) → string[]",
    desc = "按通配模式遍历并返回匹配的子目录路径列表。",
    params = {
      "pattern  string  目录匹配模式（* 单层，** 递归）。",
      "opt      table?  可选回调函数或过滤参数。",
    },
    example = 'for _, dir in ipairs(os.dirs("modules/*")) do\n    print(dir)\nend',
    notes = {
      "仅返回目录；查找文件用 os.files，同时查文件与目录用 os.filedirs。",
    },
  },
  ["os.emptydir"] = {
    sig = "os.emptydir(dir: string) → boolean",
    desc = "判断指定目录是否为空目录（不包含任何子文件或子目录）。",
    params = {
      "dir  string  待检测目录路径。",
    },
    example = 'if os.emptydir("build/tmp") then os.rmdir("build/tmp") end',
    notes = {
      "目录不存在时通常也返回 true，建议先结合 os.isdir 检查。",
    },
  },
  ["os.exec"] = {
    sig = "os.exec(cmd: string, ...) → nil",
    desc = "执行外部命令并将输出实时直通回显到终端，退出码非 0 时抛错。",
    params = {
      "cmd  string  命令字符串，支持 %s 等格式化占位符。",
      "...  any     格式化参数。",
    },
    example = 'os.exec("git status --short")',
    notes = {
      "需要静默执行请用 os.run；路径含空格时强烈建议改用数组版 os.execv。",
    },
  },
  ["os.execv"] = {
    sig = "os.execv(program: string, argv?: string[], opt?: table) → nil",
    desc = "以参数数组方式执行外部程序并实时回显输出，退出码非 0 时抛错。",
    params = {
      "program  string     可执行程序名或完整路径。",
      "argv     string[]?  参数数组（无需手动加引号转义）。",
      "opt      table?     可选 {curdir, envs, stdout, stderr, try, detach}。",
    },
    example = 'os.execv("cmake", {"--build", "build", "--config", "Release"})',
    notes = {
      "传 opt = {try = true} 时不会因非 0 退出码抛错，而是返回退出码。",
    },
  },
  ["os.exists"] = {
    sig = "os.exists(path: string) → boolean",
    desc = "判断指定路径（文件、目录或符号链接）是否存在。",
    params = {
      "path  string  待检测路径。",
    },
    example = 'if os.exists("res") then print("found") end',
    notes = {
      "若需严格区分普通文件或目录，请分别使用 os.isfile / os.isdir。",
    },
  },
  ["os.exit"] = {
    sig = "os.exit(code?: integer) → nil",
    desc = "立即退出当前 Xmake 进程并返回指定退出码。",
    params = {
      "code  integer?  进程退出码，默认 0（成功）。",
    },
    example = 'os.exit(1)',
    notes = {
      "常规构建错误建议使用 raise() 抛出异常，以便保留堆栈并支持 try/catch。",
    },
  },
  ["os.features"] = {
    sig = "os.features() → table",
    desc = "返回当前宿主机系统及运行时支持的特性标志集合。",
    params = {
      "返回  table  系统特性信息表。",
    },
    example = 'local feats = os.features()',
    notes = {
      "多用于平台适配脚本检测底层系统能力。",
    },
  },
  ["os.filedirs"] = {
    sig = "os.filedirs(pattern: string, opt?: table) → string[]",
    desc = "按通配模式同时查找匹配的文件和目录路径。",
    params = {
      "pattern  string  路径匹配模式（支持 * 和 **）。",
      "opt      table?  可选过滤选项。",
    },
    example = 'for _, p in ipairs(os.filedirs("assets/*")) do print(p) end',
    notes = {
      "只需文件用 os.files，只需目录用 os.dirs。",
    },
  },
  ["os.files"] = {
    sig = "os.files(pattern: string, opt?: table) → string[]",
    desc = "按通配模式查找匹配的文件路径列表（支持 * 单层、** 递归）。",
    params = {
      "pattern  string  文件通配模式，如 'src/**.cpp'。",
      "opt      table?  可选过滤函数或选项表。",
    },
    example = 'for _, f in ipairs(os.files("src/**.cpp")) do\n    print(f)\nend',
    notes = {
      "可传入多个模式组合，或在模式末尾用 | 排除文件。",
    },
  },
  ["os.filesize"] = {
    sig = "os.filesize(filepath: string) → integer",
    desc = "返回指定文件的字节大小。",
    params = {
      "filepath  string  文件路径。",
    },
    example = 'print("bytes:", os.filesize(target:targetfile()))',
    notes = {
      "调用前建议先用 os.isfile 确认文件存在。",
    },
  },
  ["os.fscase"] = {
    sig = "os.fscase(filepath?: string) → boolean",
    desc = "检测所在文件系统是否区分路径大小写。",
    params = {
      "filepath  string?  可选测试路径，默认检测当前目录所在分区。",
    },
    example = 'if not os.fscase() then print("大小写不敏感文件系统") end',
    notes = {
      "Windows 和默认 macOS 通常返回 false，Linux 通常返回 true。",
    },
  },
  ["os.getenv"] = {
    sig = "os.getenv(name: string) → string?",
    desc = "读取指定环境变量的值，未设置时返回 nil。",
    params = {
      "name  string  环境变量名，如 'QTDIR'、'PATH'。",
    },
    example = 'local qt = os.getenv("QTDIR")\nif qt then print(qt) end',
    notes = {
      "读取全部环境变量请用 os.getenvs()。",
    },
  },
  ["os.getenvs"] = {
    sig = "os.getenvs() → table<string, string>",
    desc = "获取当前进程所有环境变量组成的键值对字典。",
    params = {
      "返回  table<string, string>  全部环境变量表。",
    },
    example = 'local envs = os.getenvs()\nprint(envs.PATH)',
    notes = {
      "常与 os.joinenvs / os.setenvs 配合定制子进程环境。",
    },
  },
  ["os.getpid"] = {
    sig = "os.getpid() → integer",
    desc = "返回当前 Xmake 进程的操作系统进程 ID（PID）。",
    params = {
      "返回  integer  当前进程 PID。",
    },
    example = 'local pid = os.getpid()',
    notes = {
      "适合生成带进程号隔离的临时文件或锁文件名。",
    },
  },
  ["os.getwinsize"] = {
    sig = "os.getwinsize() → table?",
    desc = "获取当前终端窗口的行列尺寸（width / height）。",
    params = {
      "返回  {width: integer, height: integer}?  非交互终端时可能返回 nil。",
    },
    example = 'local sz = os.getwinsize()\nif sz then print(sz.width, sz.height) end',
    notes = {
      "用于自适应终端宽度输出表格或进度条。",
    },
  },
  ["os.host"] = {
    sig = "os.host() → string",
    desc = "返回运行 Xmake 的宿主机操作系统名（windows / linux / macosx / bsd）。",
    params = {
      "返回  string  宿主机系统名。",
    },
    example = 'if os.host() == "windows" then print("Windows host") end',
    notes = {
      "判断可用更简洁的 os.is_host(\"windows\")。",
    },
  },
  ["os.iorun"] = {
    sig = "os.iorun(cmd: string, ...) → string, string",
    desc = "执行外部命令并静默捕获其标准输出（stdout）与标准错误（stderr）。",
    params = {
      "cmd  string  命令字符串，支持格式化占位符。",
      "...  any     格式化参数。",
    },
    example = 'local out = os.iorun("git rev-parse --short HEAD"):trim()',
    notes = {
      "命令返回非 0 退出码时会抛错（可包在 try{} 中）；路径含空格建议用 os.iorunv。",
    },
  },
  ["os.iorunv"] = {
    sig = "os.iorunv(program: string, argv?: string[], opt?: table) → string, string",
    desc = "以参数数组形式执行外部程序并捕获 stdout 与 stderr 文本。",
    params = {
      "program  string     可执行程序路径或名称。",
      "argv     string[]?  参数数组。",
      "opt      table?     可选 {curdir, envs, stdin}。",
    },
    example = 'local out, err = os.iorunv("git", {"rev-parse", "--short", "HEAD"})',
    notes = {
      "推荐替代 os.iorun，无需担心空格或特殊字符转义问题。",
    },
  },
  ["os.is_arch"] = {
    sig = "os.is_arch(arch: string, ...) → boolean",
    desc = "判断宿主机 CPU 架构是否匹配给定名称。",
    params = {
      "arch  string  架构名，如 'x64'、'arm64'，可传多个。",
    },
    example = 'if os.is_arch("x64", "x86_64") then print("64-bit x86 host") end',
    notes = {
      "判断构建目标架构请用 is_arch() 或 target:is_arch()。",
    },
  },
  ["os.is_host"] = {
    sig = "os.is_host(host: string, ...) → boolean",
    desc = "判断宿主机操作系统是否匹配给定名称。",
    params = {
      "host  string  系统名：'windows'、'linux'、'macosx' 等。",
    },
    example = 'if os.is_host("windows") then print("win") end',
    notes = {
      "等价于全局 is_host()。",
    },
  },
  ["os.is_subarch"] = {
    sig = "os.is_subarch(subarch: string, ...) → boolean",
    desc = "判断宿主机子系统架构（如 MSYS2/Cygwin 环境架构）。",
    params = {
      "subarch  string  子系统架构名，可传多个。",
    },
    example = 'if os.is_subarch("x86_64") then print("msys x64") end',
    notes = {
      "在原生 Windows/Linux 环境中通常与 os.is_arch 一致。",
    },
  },
  ["os.is_subhost"] = {
    sig = "os.is_subhost(subhost: string, ...) → boolean",
    desc = "判断宿主机子系统类型（如 msys、cygwin）。",
    params = {
      "subhost  string  子系统名，可传多个。",
    },
    example = 'if os.is_subhost("msys") then print("MSYS2 shell") end',
    notes = {
      "等价于沙箱全局 is_subhost()。",
    },
  },
  ["os.isdir"] = {
    sig = "os.isdir(dir: string) → boolean",
    desc = "判断指定路径是否为存在的目录。",
    params = {
      "dir  string  待检查路径。",
    },
    example = 'if os.isdir("assets") then print("assets ready") end',
    notes = {
      "指向普通文件时返回 false；文件与目录都接受请用 os.exists。",
    },
  },
  ["os.isexec"] = {
    sig = "os.isexec(filepath: string) → boolean",
    desc = "判断指定文件是否存在且具备可执行权限（Windows 会检查扩展名）。",
    params = {
      "filepath  string  文件路径或命令路径。",
    },
    example = 'if os.isexec(tool_path) then os.runv(tool_path) end',
    notes = {
      "查找 PATH 中的外部工具更推荐使用 import(\"lib.detect.find_tool\")。",
    },
  },
  ["os.isfile"] = {
    sig = "os.isfile(filepath: string) → boolean",
    desc = "判断指定路径是否为存在的普通文件。",
    params = {
      "filepath  string  待检查文件路径。",
    },
    example = 'if os.isfile("VERSION") then\n    print(io.readfile("VERSION"))\nend',
    notes = {
      "指向目录时返回 false。",
    },
  },
  ["os.islink"] = {
    sig = "os.islink(filepath: string) → boolean",
    desc = "判断指定路径是否为符号链接（Symlink）。",
    params = {
      "filepath  string  待检查路径。",
    },
    example = 'if os.islink(p) then print(os.readlink(p)) end',
    notes = {
      "可配合 os.readlink 读取链接指向的实际目标。",
    },
  },
  ["os.isroot"] = {
    sig = "os.isroot() → boolean",
    desc = "判断当前进程是否以管理员 / root 超级用户权限运行。",
    params = {
      "返回  boolean  拥有 root/管理员权限返回 true。",
    },
    example = 'if os.isroot() then wprint("不建议使用 root 直接构建") end',
    notes = {
      "在执行系统目录安装前可用于检查权限。",
    },
  },
  ["os.joinenvs"] = {
    sig = "os.joinenvs(envs: table, oldenvs?: table) → table",
    desc = "将新环境变量表与旧环境表按路径分隔符合并，返回新字典（不改当前进程）。",
    params = {
      "envs     table   待追加合并的新环境变量表。",
      "oldenvs  table?  基础环境表，默认使用当前 os.getenvs()。",
    },
    example = 'local envs = os.joinenvs({PATH = "/opt/bin"})\nos.runv("mytool", {}, {envs = envs})',
    notes = {
      "适合为单次子进程调用构造独立 envs 而不污染当前全局环境。",
    },
  },
  ["os.ln"] = {
    sig = "os.ln(srcpath: string, dstpath: string, opt?: table) → nil",
    desc = "创建符号链接（或硬链接），失败时抛出异常。",
    params = {
      "srcpath  string  源目标路径。",
      "dstpath  string  链接文件路径。",
      "opt      table?  可选 {force = true}（覆盖已存在链接）。",
    },
    example = 'os.ln("libdemo.so.1.2", "libdemo.so", {force = true})',
    notes = {
      "Windows 下创建符号链接可能需要开启开发者模式或管理员权限。",
    },
  },
  ["os.match"] = {
    sig = "os.match(pattern: string, mode?: boolean|string, opt?: table) → string[]",
    desc = "底层通配路径匹配函数（os.files / os.dirs / os.filedirs 的统一实现）。",
    params = {
      "pattern  string          通配路径模式。",
      "mode     boolean|string? true 仅目录，false 仅文件，nil 文件和目录均匹配。",
      "opt      table?          可选过滤回调或选项表。",
    },
    example = 'local list = os.match("src/**.h", false)',
    notes = {
      "常规代码建议直接用语义更清晰的 os.files / os.dirs / os.filedirs。",
    },
  },
  ["os.mclock"] = {
    sig = "os.mclock() → integer",
    desc = "返回单调递增的毫秒级计时器时间戳（适合计算代码耗时）。",
    params = {
      "返回  integer  单调时钟毫秒数。",
    },
    example = 'local t0 = os.mclock()\n-- 执行耗时操作\nprint("elapsed ms:", os.mclock() - t0)',
    notes = {
      "不受系统时间回拨影响，仅用于计算时间差。",
    },
  },
  ["os.meminfo"] = {
    sig = "os.meminfo(name?: string) → any",
    desc = "查询宿主机物理内存使用情况（总内存、可用内存、使用率等）。",
    params = {
      "name  string?  字段名如 'totalsize'、'availsize'、'usagerate'；省略返回整表。",
    },
    example = 'print("total MB:", os.meminfo("totalsize"))',
    notes = {
      "内存单位通常为 MB，可用于按内存容量限制链接并行度。",
    },
  },
  ["os.mkdir"] = {
    sig = "os.mkdir(dir: string, ...) → nil",
    desc = "递归创建单级或多级目录（已存在时安全忽略）。",
    params = {
      "dir  string  要创建的目录路径，可一次传入多个。",
    },
    example = 'os.mkdir(path.join(target:targetdir(), "plugins"))',
    notes = {
      "无需事先逐层判断父目录是否存在。",
    },
  },
  ["os.mtime"] = {
    sig = "os.mtime(filepath: string) → integer",
    desc = "返回文件或目录的最后修改时间（Unix 秒级时间戳，不存在返回 0）。",
    params = {
      "filepath  string  文件或目录路径。",
    },
    example = 'if os.mtime(src) > os.mtime(dst) then os.cp(src, dst) end',
    notes = {
      "常用于自定义代码生成脚本中做简单的增量时间戳判断。",
    },
  },
  ["os.mv"] = {
    sig = "os.mv(srcpath: string, dstpath: string, opt?: table) → nil",
    desc = "移动或重命名文件/目录，失败时抛出异常。",
    params = {
      "srcpath  string  源路径（支持通配符）。",
      "dstpath  string  目标路径。",
      "opt      table?  可选 {rootdir = ...}。",
    },
    example = 'os.mv("report.tmp", "report.txt")',
    notes = {
      "目标文件已存在时会被覆盖；允许静默失败请用 os.trymv。",
    },
  },
  ["os.nuldev"] = {
    sig = "os.nuldev(input?: boolean) → string",
    desc = "返回跨平台的空设备路径（Windows 为 nul，Unix 为 /dev/null）。",
    params = {
      "input  boolean?  可选，是否用作输入重定向。",
    },
    example = 'os.execv("tool", {}, {stdout = os.nuldev(), stderr = os.nuldev()})',
    notes = {
      "屏蔽子进程输出时比硬编码 /dev/null 具有更好的跨平台兼容性。",
    },
  },
  ["os.pbcopy"] = {
    sig = "os.pbcopy(data: string) → nil",
    desc = "将文本内容写入操作系统剪贴板。",
    params = {
      "data  string  要复制的文本内容。",
    },
    example = 'os.pbcopy(target:targetfile())',
    notes = {
      "读取剪贴板请使用 os.pbpaste。",
    },
  },
  ["os.pbpaste"] = {
    sig = "os.pbpaste() → string?",
    desc = "读取当前操作系统剪贴板中的文本内容。",
    params = {
      "返回  string?  剪贴板文本，无文本或不可用时返回 nil。",
    },
    example = 'local clip = os.pbpaste()',
    notes = {
      "写入剪贴板请使用 os.pbcopy。",
    },
  },
  ["os.programdir"] = {
    sig = "os.programdir() → string",
    desc = "返回 Xmake 自身安装目录路径（包含内置 rules/modules）。",
    params = {
      "返回  string  Xmake 安装根目录。",
    },
    example = 'print("xmake dir:", os.programdir())',
    notes = {
      "可执行文件本身路径请用 os.programfile()。",
    },
  },
  ["os.programfile"] = {
    sig = "os.programfile() → string",
    desc = "返回当前运行的 xmake 可执行文件完整路径。",
    params = {
      "返回  string  xmake.exe 或 xmake 的完整路径。",
    },
    example = 'os.execv(os.programfile(), {"--version"})',
    notes = {
      "在脚本中递归调用 xmake 子命令时使用此路径最可靠。",
    },
  },
  ["os.projectdir"] = {
    sig = "os.projectdir() → string",
    desc = "返回当前工程根目录路径（顶层 xmake.lua 所在目录）。",
    params = {
      "返回  string  项目根目录绝对路径。",
    },
    example = 'local root = os.projectdir()\nlocal ver = path.join(root, "VERSION")',
    notes = {
      "无论当前工作目录是否被 os.cd 改变，始终返回项目根目录。",
    },
  },
  ["os.projectfile"] = {
    sig = "os.projectfile() → string",
    desc = "返回当前工程顶层 xmake.lua 的完整文件路径。",
    params = {
      "返回  string  顶层 xmake.lua 路径。",
    },
    example = 'print("project file:", os.projectfile())',
    notes = {
      "工程目录请用 os.projectdir()。",
    },
  },
  ["os.raise"] = {
    sig = "os.raise(msg?: string, ...) → nil",
    desc = "抛出格式化构建错误并中止当前操作（可被 try/catch 捕获）。",
    params = {
      "msg  string?  错误提示消息，支持 %s/%d 格式化。",
      "...  any      格式化参数。",
    },
    example = 'if not os.isfile("config.ini") then\n    os.raise("缺少配置文件: %s", "config.ini")\nend',
    notes = {
      "沙箱中也可直接简写为 raise(...)。",
    },
  },
  ["os.readlink"] = {
    sig = "os.readlink(symlink: string) → string?",
    desc = "读取符号链接指向的目标路径。",
    params = {
      "symlink  string  符号链接文件路径。",
    },
    example = 'if os.islink(p) then print(os.readlink(p)) end',
    notes = {
      "非符号链接或读取失败时返回 nil。",
    },
  },
  ["os.rm"] = {
    sig = "os.rm(filepath: string, opt?: table) → nil",
    desc = "删除文件或递归删除目录（支持通配符），失败时抛错。",
    params = {
      "filepath  string  要删除的文件、目录或通配模式。",
      "opt       table?  可选选项表。",
    },
    example = 'local tmp = path.join(target:targetdir(), "report.tmp")\nif os.isfile(tmp) then os.rm(tmp) end',
    notes = {
      "务必确认路径属于临时产物，避免宽泛通配符误删源码；允许静默失败请用 os.tryrm。",
    },
  },
  ["os.rmdir"] = {
    sig = "os.rmdir(dir: string, opt?: table) → nil",
    desc = "删除目录（默认递归删除目录内所有内容）。",
    params = {
      "dir  string  目标目录路径。",
      "opt  table?  可选 {emptydirs = true}（仅清理空目录）。",
    },
    example = 'os.rmdir(path.join(target:targetdir(), "tmp_cache"))',
    notes = {
      "删除不存在的目录不会报错。",
    },
  },
  ["os.run"] = {
    sig = "os.run(cmd: string, ...) → nil",
    desc = "静默运行外部命令（正常时不输出回显，仅在 -v 或出错时展示），非 0 退出码抛错。",
    params = {
      "cmd  string  命令字符串，支持格式化占位符。",
      "...  any     格式化参数。",
    },
    example = 'os.run("cmake -S . -B build")',
    notes = {
      "路径可能含空格时推荐用参数数组版 os.runv；需要实时回显请用 os.exec / os.execv。",
    },
  },
  ["os.runv"] = {
    sig = "os.runv(program: string, argv?: string[], opt?: table) → nil",
    desc = "以参数数组形式静默运行外部程序，退出码非 0 时抛错。",
    params = {
      "program  string     可执行程序路径或名称。",
      "argv     string[]?  参数数组。",
      "opt      table?     可选 {curdir, envs, stdout, stderr, stdin}。",
    },
    example = 'os.runv("windeployqt", {"--no-translations", target:targetfile()})',
    notes = {
      "最安全的外部命令调用方式，无需手工转义参数中的空格与引号。",
    },
  },
  ["os.scriptdir"] = {
    sig = "os.scriptdir() → string",
    desc = "返回当前正在执行的 xmake.lua 或脚本模块文件所在的目录。",
    params = {
      "返回  string  当前脚本所在目录绝对路径。",
    },
    example = 'local cfg = path.join(os.scriptdir(), "template.in")',
    notes = {
      "在被 includes() 加载的子脚本中指向子目录，区别于始终指向顶层的 os.projectdir()。",
    },
  },
  ["os.setenv"] = {
    sig = "os.setenv(name: string, value?: string, ...) → boolean",
    desc = "覆盖设置当前进程的指定环境变量（传 nil 可清除该变量）。",
    params = {
      "name   string   环境变量名。",
      "value  string?  新值；传多个时自动按路径分隔符连接。",
    },
    example = 'os.setenv("QT_QPA_PLATFORM", "offscreen")',
    notes = {
      "如需在原值上追加而非覆盖，请使用 os.addenv。",
    },
  },
  ["os.setenvp"] = {
    sig = "os.setenvp(name: string, values: string|string[], sep?: string) → boolean",
    desc = "使用自定义分隔符覆盖设置环境变量。",
    params = {
      "name    string           环境变量名。",
      "values  string|string[]  值或值数组。",
      "sep     string?          连接分隔符，默认为 path.envsep()。",
    },
    example = 'os.setenvp("MY_LIST", {"a", "b", "c"}, ",")',
    notes = {
      "追加语义请用 os.addenvp。",
    },
  },
  ["os.setenvs"] = {
    sig = "os.setenvs(envs: table<string, string>) → table",
    desc = "整体替换当前进程的环境变量集合，并返回替换前的旧环境表。",
    params = {
      "envs  table  新的环境变量字典。",
    },
    example = 'local old = os.addenvs({FOO = "1"})\nos.setenvs(old)',
    notes = {
      "通常配合 os.addenvs / os.getenvs 用于恢复环境快照。",
    },
  },
  ["os.shell"] = {
    sig = "os.shell() → string",
    desc = "返回当前宿主机默认 shell 类型名（如 pwsh、bash、zsh、sh）。",
    params = {
      "返回  string  shell 名称。",
    },
    example = 'print("shell:", os.shell())',
    notes = {
      "用于生成 shell 补全脚本或区分命令语法。",
    },
  },
  ["os.sleep"] = {
    sig = "os.sleep(ms: integer) → nil",
    desc = "让当前协程/任务休眠指定毫秒数。",
    params = {
      "ms  integer  休眠时长（毫秒）。",
    },
    example = 'os.sleep(500) -- 等待 500 毫秒',
    notes = {
      "在并行任务调度中只会挂起当前协程，不会阻塞其他并行构建任务。",
    },
  },
  ["os.strerror"] = {
    sig = "os.strerror(errno?: integer) → string",
    desc = "将系统错误码转换为可读错误描述字符串。",
    params = {
      "errno  integer?  可选错误码，省略时取最近一次 os.syserror()。",
    },
    example = 'print(os.strerror(os.syserror()))',
    notes = {
      "常与底层文件/进程错误诊断配合使用。",
    },
  },
  ["os.subarch"] = {
    sig = "os.subarch() → string",
    desc = "返回宿主机子系统架构（MSYS2/Cygwin 等子环境下可能不同于 os.arch）。",
    params = {
      "返回  string  子系统架构名。",
    },
    example = 'print("subarch:", os.subarch())',
    notes = {
      "判断可用 os.is_subarch()。",
    },
  },
  ["os.subhost"] = {
    sig = "os.subhost() → string",
    desc = "返回宿主机子系统名称（如 msys、cygwin，非子环境时等于 os.host）。",
    params = {
      "返回  string  子系统名称。",
    },
    example = 'print("subhost:", os.subhost())',
    notes = {
      "判断可用 os.is_subhost()。",
    },
  },
  ["os.syserror"] = {
    sig = "os.syserror() → integer",
    desc = "获取最近一次底层操作系统调用的错误码（errno / GetLastError）。",
    params = {
      "返回  integer  系统错误码，0 表示无错误。",
    },
    example = 'local err = os.syserror()',
    notes = {
      "可配合 os.strerror(err) 转为可读文本。",
    },
  },
  ["os.term"] = {
    sig = "os.term() → string?",
    desc = "返回当前终端类型标识（如 xterm-256color、windows terminal 等）。",
    params = {
      "返回  string?  终端标识字符串。",
    },
    example = 'print("term:", os.term())',
    notes = {
      "用于判断彩色与 Unicode 终端显示能力。",
    },
  },
  ["os.time"] = {
    sig = "os.time(tbl?: table) → integer",
    desc = "返回当前 Unix 秒级时间戳，或将日期表转换为时间戳。",
    params = {
      "tbl  table?  可选 {year, month, day, hour, min, sec} 表。",
    },
    example = 'local now = os.time()',
    notes = {
      "高精度耗时测量请用 os.mclock()。",
    },
  },
  ["os.tmpdir"] = {
    sig = "os.tmpdir(opt?: table) → string",
    desc = "返回 Xmake 为当前会话分配的临时目录路径。",
    params = {
      "opt  table?  可选 {ramdisk = false}。",
    },
    example = 'local tmp = path.join(os.tmpdir(), "my_work")\nos.mkdir(tmp)',
    notes = {
      "单次临时文件路径可直接调用 os.tmpfile()。",
    },
  },
  ["os.tmpfile"] = {
    sig = "os.tmpfile(key?: string|table) → string",
    desc = "返回一个唯一的临时文件路径（不自动创建文件本身）。",
    params = {
      "key  string|table?  可选种子标识，相同 key 在同会话内映射到固定临时路径。",
    },
    example = 'local tmp = os.tmpfile() .. ".json"\nio.writefile(tmp, "{}")',
    notes = {
      "使用完毕后建议用 os.tryrm(tmp) 及时清理。",
    },
  },
  ["os.touch"] = {
    sig = "os.touch(filepath: string, opt?: table) → nil",
    desc = "更新文件修改时间为当前时间；若文件不存在则创建空文件。",
    params = {
      "filepath  string  目标文件路径。",
      "opt       table?  可选参数。",
    },
    example = 'os.touch(path.join(target:autogendir(), ".stamp"))',
    notes = {
      "常用于生成或刷新自定义构建步骤的时间戳标记文件。",
    },
  },
  ["os.trycp"] = {
    sig = "os.trycp(srcpath: string, dstpath: string, opt?: table) → boolean",
    desc = "尝试复制文件或目录；失败时不抛错，而是返回 false。",
    params = {
      "srcpath  string  源路径或通配模式。",
      "dstpath  string  目标路径。",
      "opt      table?  同 os.cp 选项表。",
    },
    example = 'os.trycp("optional/*.dll", target:targetdir())',
    notes = {
      "适合复制可能不存在的可选资源或调试符号文件。",
    },
  },
  ["os.trymv"] = {
    sig = "os.trymv(srcpath: string, dstpath: string, opt?: table) → boolean",
    desc = "尝试移动或重命名文件/目录；失败时不抛错，返回 false。",
    params = {
      "srcpath  string  源路径。",
      "dstpath  string  目标路径。",
      "opt      table?  可选参数。",
    },
    example = 'os.trymv("old.log", "old.log.bak")',
    notes = {
      "严格模式（失败即中断）请使用 os.mv。",
    },
  },
  ["os.tryrm"] = {
    sig = "os.tryrm(filepath: string, opt?: table) → boolean",
    desc = "尝试删除文件或目录；目标不存在或被占用时不抛错，返回布尔结果。",
    params = {
      "filepath  string  待删除路径或通配模式。",
      "opt       table?  可选参数。",
    },
    example = 'os.tryrm(tmpfile)',
    notes = {
      "在 finally 或清理钩子中优先使用 os.tryrm 避免掩盖主错误。",
    },
  },
  ["os.vcp"] = {
    sig = "os.vcp(srcpath: string, dstpath: string, opt?: table) → nil",
    desc = "带详细日志（-v 时回显复制操作）的 os.cp。",
    params = {
      "srcpath  string  源路径或通配模式。",
      "dstpath  string  目标路径。",
      "opt      table?  同 os.cp 选项表。",
    },
    example = 'os.vcp("assets/*.qm", target:targetdir())',
    notes = {
      "在安装或部署脚本中使用便于 xmake -v 追踪文件拷贝明细。",
    },
  },
  ["os.vexec"] = {
    sig = "os.vexec(cmd: string, ...) → nil",
    desc = "先在 -v 模式下打印命令行，再通过 os.exec 执行并实时回显输出。",
    params = {
      "cmd  string  命令字符串，支持格式化占位符。",
      "...  any     格式化参数。",
    },
    example = 'os.vexec("ctest --output-on-failure")',
    notes = {
      "参数数组版本请使用 os.vexecv。",
    },
  },
  ["os.vexecv"] = {
    sig = "os.vexecv(program: string, argv?: string[], opt?: table) → nil",
    desc = "在 -v 模式下打印完整命令，再以参数数组形式执行并实时回显输出。",
    params = {
      "program  string     可执行程序路径或名称。",
      "argv     string[]?  参数数组。",
      "opt      table?     同 os.execv 选项表。",
    },
    example = 'os.vexecv("cmake", {"--build", "build"})',
    notes = {
      "排查自定义构建工具参数时非常直观。",
    },
  },
  ["os.vln"] = {
    sig = "os.vln(srcpath: string, dstpath: string, opt?: table) → nil",
    desc = "带详细日志（-v 时回显）的符号链接创建函数 os.ln。",
    params = {
      "srcpath  string  源目标路径。",
      "dstpath  string  链接文件路径。",
      "opt      table?  可选 {force = true}。",
    },
    example = 'os.vln("libfoo.so.1", "libfoo.so", {force = true})',
    notes = {
      "功能同 os.ln，额外在 verbose 模式下输出链接日志。",
    },
  },
  ["os.vmv"] = {
    sig = "os.vmv(srcpath: string, dstpath: string, opt?: table) → nil",
    desc = "带详细日志（-v 时回显）的文件/目录移动函数 os.mv。",
    params = {
      "srcpath  string  源路径。",
      "dstpath  string  目标路径。",
      "opt      table?  同 os.mv 选项表。",
    },
    example = 'os.vmv("out.tmp", "out.bin")',
    notes = {
      "功能同 os.mv，在 xmake -v 下显示移动路径。",
    },
  },
  ["os.vrm"] = {
    sig = "os.vrm(filepath: string, opt?: table) → nil",
    desc = "带详细日志（-v 时回显）的文件/目录删除函数 os.rm。",
    params = {
      "filepath  string  待删除路径或通配模式。",
      "opt       table?  同 os.rm 选项表。",
    },
    example = 'os.vrm("$(builddir)/stale/*.tmp")',
    notes = {
      "功能同 os.rm，在 xmake -v 下显示被删除项。",
    },
  },
  ["os.vrun"] = {
    sig = "os.vrun(cmd: string, ...) → nil",
    desc = "在 -v 模式下打印命令行，并以静默模式（os.run）执行外部命令。",
    params = {
      "cmd  string  命令字符串，支持格式化占位符。",
      "...  any     格式化参数。",
    },
    example = 'os.vrun("doxygen Doxyfile")',
    notes = {
      "参数数组版本请使用 os.vrunv。",
    },
  },
  ["os.vrunv"] = {
    sig = "os.vrunv(program: string, argv?: string[], opt?: table) → nil",
    desc = "在 -v 模式下打印完整命令，并以参数数组静默执行外部程序。",
    params = {
      "program  string     可执行程序路径或名称。",
      "argv     string[]?  参数数组。",
      "opt      table?     同 os.runv 选项表。",
    },
    example = 'os.vrunv("uic", {"-o", header, uifile})',
    notes = {
      "编写自定义编译/代码生成规则时推荐使用的标准调用方式。",
    },
  },
  ["os.workingdir"] = {
    sig = "os.workingdir() → string",
    desc = "返回启动 xmake 命令时的原始工作目录路径。",
    params = {
      "返回  string  用户启动命令时的初始目录。",
    },
    example = 'print("launched from:", os.workingdir())',
    notes = {
      "即使在子目录执行 xmake，os.projectdir() 指向工程根，而 os.workingdir() 指向启动目录。",
    },
  },
  ["os.xmakever"] = {
    sig = "os.xmakever() → Semver",
    desc = "返回当前运行中的 Xmake 版本对象（支持字符串比较与 semver 比较）。",
    params = {
      "返回  Semver  支持 :ge('2.9.0')、:lt(...)、tostring() 等。",
    },
    example = 'if os.xmakever():ge("2.9.0") then\n    print("xmake >= 2.9.0")\nend',
    notes = {
      "也可在顶层描述域用 set_xmakever(\"2.9.0\") 声明最低版本要求。",
    },
  },
}
