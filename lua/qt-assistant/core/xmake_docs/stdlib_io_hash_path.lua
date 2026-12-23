-- Xmake 中文 API 文档：57 个 hash.* / io.* / path.* 脚本库函数
return {
  -- hash.*
  ["hash.md5"] = {
    sig = "hash.md5(file_or_data: string|Bytes) → string",
    desc = "计算指定文件或字节缓冲区的 MD5 十六进制摘要（32 位小写）。",
    params = {
      "file_or_data  string|Bytes  文件路径或 bytes 对象。",
    },
    example = 'local digest = hash.md5("app.zip")',
    notes = {
      "传入字符串时默认视为文件路径；如需对内存字符串求哈希请用 hash.strhash* 或 bytes(str)。",
    },
  },
  ["hash.rand128"] = {
    sig = "hash.rand128() → string",
    desc = "生成 128 位随机十六进制字符串（32 字符）。",
    params = {
      "返回  string  128 位随机 hex 字符串。",
    },
    example = 'local token = hash.rand128()',
    notes = {
      "适合生成随机临时标识或缓存后缀。",
    },
  },
  ["hash.rand32"] = {
    sig = "hash.rand32() → string",
    desc = "生成 32 位随机十六进制字符串（8 字符）。",
    params = {
      "返回  string  32 位随机 hex 字符串。",
    },
    example = 'local id = hash.rand32()',
    notes = {
      "更低碰撞率请使用 hash.rand64() / hash.rand128() / hash.uuid4()。",
    },
  },
  ["hash.rand64"] = {
    sig = "hash.rand64() → string",
    desc = "生成 64 位随机十六进制字符串（16 字符）。",
    params = {
      "返回  string  64 位随机 hex 字符串。",
    },
    example = 'local id = hash.rand64()',
    notes = {
      "适用于短随机标识符生成。",
    },
  },
  ["hash.sha1"] = {
    sig = "hash.sha1(file_or_data: string|Bytes) → string",
    desc = "计算指定文件或字节数据的 SHA-1 十六进制摘要（40 字符）。",
    params = {
      "file_or_data  string|Bytes  文件路径或 bytes 对象。",
    },
    example = 'local digest = hash.sha1(target:targetfile())',
    notes = {
      "安全校验场景建议优先使用 hash.sha256。",
    },
  },
  ["hash.sha256"] = {
    sig = "hash.sha256(file_or_data: string|Bytes) → string",
    desc = "计算指定文件或字节数据的 SHA-256 摘要（64 位十六进制）。",
    params = {
      "file_or_data  string|Bytes  文件路径或 bytes 对象。",
    },
    example = 'if os.isfile(src) and os.isfile(dst) and hash.sha256(src) ~= hash.sha256(dst) then\n    os.cp(src, dst)\nend',
    notes = {
      "也是 add_versions 校验包文件完整性的标准摘要算法。",
    },
  },
  ["hash.strhash128"] = {
    sig = "hash.strhash128(str: string) → string",
    desc = "直接对字符串内容计算 128 位哈希摘要（不把参数当作文件路径）。",
    params = {
      "str  string  待计算哈希的字符串。",
    },
    example = 'local key = hash.strhash128("my-cache-key")',
    notes = {
      "计算速度极快，适合生成构建缓存键或目录名。",
    },
  },
  ["hash.strhash32"] = {
    sig = "hash.strhash32(str: string) → string",
    desc = "直接对字符串内容计算 32 位哈希摘要。",
    params = {
      "str  string  待计算哈希的字符串。",
    },
    example = 'local key = hash.strhash32("foo/bar.cpp")',
    notes = {
      "适合短哈希后缀；防碰撞要求高时请用 hash.strhash128。",
    },
  },
  ["hash.strhash64"] = {
    sig = "hash.strhash64(str: string) → string",
    desc = "直接对字符串内容计算 64 位哈希摘要。",
    params = {
      "str  string  待计算哈希的字符串。",
    },
    example = 'local key = hash.strhash64("target-config-v1")',
    notes = {
      "字符串内存哈希专用，不会访问磁盘。",
    },
  },
  ["hash.uuid"] = {
    sig = "hash.uuid(str?: string) → string",
    desc = "生成标准 UUID 字符串；传入种子字符串时生成确定性 UUID。",
    params = {
      "str  string?  可选种子字符串；省略时生成随机 UUID4。",
    },
    example = 'local guid = hash.uuid("my-project-target")',
    notes = {
      "生成 Visual Studio .vcxproj 项目 GUID 时非常常用（同输入始终稳定）。",
    },
  },
  ["hash.uuid4"] = {
    sig = "hash.uuid4(str?: string) → string",
    desc = "生成标准 UUID v4（格式如 XXXXXXXX-XXXX-4XXX-XXXX-XXXXXXXXXXXX）。",
    params = {
      "str  string?  可选种子；省略时随机生成。",
    },
    example = 'local id = hash.uuid4()',
    notes = {
      "与 hash.uuid() 类似，显式指定 UUID v4 格式。",
    },
  },
  ["hash.xxhash128"] = {
    sig = "hash.xxhash128(file_or_data: string|Bytes) → string",
    desc = "计算文件或字节数据的 128 位 xxHash 极速非加密哈希。",
    params = {
      "file_or_data  string|Bytes  文件路径或 bytes 对象。",
    },
    example = 'local h = hash.xxhash128("large.bin")',
    notes = {
      "比 SHA256 快数倍，适合本地缓存和文件变更比对。",
    },
  },
  ["hash.xxhash32"] = {
    sig = "hash.xxhash32(file_or_data: string|Bytes) → string",
    desc = "计算文件或字节数据的 32 位 xxHash 快速哈希。",
    params = {
      "file_or_data  string|Bytes  文件路径或 bytes 对象。",
    },
    example = 'local h = hash.xxhash32("data.bin")',
    notes = {
      "极速本地校验；碰撞敏感场景建议改用 hash.xxhash128。",
    },
  },
  ["hash.xxhash64"] = {
    sig = "hash.xxhash64(file_or_data: string|Bytes) → string",
    desc = "计算文件或字节数据的 64 位 xxHash 快速哈希。",
    params = {
      "file_or_data  string|Bytes  文件路径或 bytes 对象。",
    },
    example = 'local h = hash.xxhash64("data.bin")',
    notes = {
      "在速度与碰撞率之间取得良好平衡。",
    },
  },

  -- io.*
  ["io.cat"] = {
    sig = "io.cat(filepath: string, linecount?: integer, opt?: table) → nil",
    desc = "将文本文件内容（或前 N 行）直接打印到终端。",
    params = {
      "filepath   string    文件路径。",
      "linecount  integer?  可选最大输出行数，省略则输出全文。",
      "opt        table?    可选 {encoding = 'utf8'}。",
    },
    example = 'io.cat("build.log", 50)',
    notes = {
      "查看文件末尾 N 行请使用 io.tail。",
    },
  },
  ["io.convert"] = {
    sig = "io.convert(inputfile: string, outputfile: string, opt?: table) → nil",
    desc = "转换文件的字符编码（如 GBK ↔ UTF-8 / UTF-16）。",
    params = {
      "inputfile   string  源文件路径。",
      "outputfile  string  输出文件路径。",
      "opt         table?  {from = 'gbk', to = 'utf8'}。",
    },
    example = 'io.convert("src.txt", "dst.txt", {from = "gbk", to = "utf8"})',
    notes = {
      "支持 utf8、utf16、utf16le、gbk、ansi 等常见编码。",
    },
  },
  ["io.flush"] = {
    sig = "io.flush() → nil",
    desc = "立即刷新标准输出（stdout）缓冲区。",
    params = {
      "无参数。",
    },
    example = 'io.write("processing...")\nio.flush()',
    notes = {
      "在无换行输出进度或交互提示前调用可确保立即显示。",
    },
  },
  ["io.gsub"] = {
    sig = "io.gsub(filepath: string, pattern: string, replace: string|function, opt?: table) → string, integer",
    desc = "用 Lua 模式正则原地查找并替换文件内容（类似 string.gsub）。",
    params = {
      "filepath  string           目标文件路径。",
      "pattern   string           Lua 模式表达式。",
      "replace   string|function  替换文本或回调函数。",
      "opt       table?           可选 {encoding = 'utf8'}。",
    },
    example = 'io.gsub("CMakeLists.txt", "VERSION%s+%d+%.%d+", "VERSION 2.0")',
    notes = {
      "若要做纯字面量替换（不解析正则特殊字符），请改用 io.replace(..., {plain = true})。",
    },
  },
  ["io.insert"] = {
    sig = "io.insert(filepath: string, lineidx: integer, text: string, opt?: table) → nil",
    desc = "在文本文件的指定行号位置插入一行内容。",
    params = {
      "filepath  string   目标文件路径。",
      "lineidx   integer  插入位置（1 为首行前）。",
      "text      string   要插入的文本内容。",
    },
    example = 'io.insert("src/config.h", 1, "#pragma once")',
    notes = {
      "会自动写回原文件。",
    },
  },
  ["io.isatty"] = {
    sig = "io.isatty(file?: File) → boolean",
    desc = "判断标准流或指定文件对象是否连接到交互式终端（TTY）。",
    params = {
      "file  File?  可选文件对象，默认检测 stdout。",
    },
    example = 'if io.isatty() then cprint("${green}interactive") end',
    notes = {
      "重定向到管道或日志文件时返回 false。",
    },
  },
  ["io.lines"] = {
    sig = "io.lines(filepath: string, opt?: table) → fun(): string?",
    desc = "返回一个逐行读取文件的迭代器，适合处理大文件。",
    params = {
      "filepath  string  文件路径。",
      "opt       table?  可选 {encoding = 'utf8', continuation = '\\\\'}。",
    },
    example = 'for line in io.lines("deps.txt") do\n    print(line)\nend',
    notes = {
      "迭代结束后会自动关闭文件句柄；小文件可直接用 io.readfile。",
    },
  },
  ["io.load"] = {
    sig = "io.load(filepath: string, opt?: table) → any",
    desc = "从文件反序列化加载此前由 io.save 保存的 Lua 表或基础值。",
    params = {
      "filepath  string  数据文件路径。",
      "opt       table?  可选 {encoding = 'utf8'}。",
    },
    example = 'local cache = io.load("build/state.lua") or {}',
    notes = {
      "与 io.save 成对使用，非常适合缓存结构化构建元数据。",
    },
  },
  ["io.open"] = {
    sig = "io.open(filepath: string, mode?: string, opt?: table) → File?, string?",
    desc = "打开文件并返回 Xmake 增强的 File 对象（支持编码与块读写）。",
    params = {
      "filepath  string   文件路径（写入时自动创建父目录）。",
      "mode      string?  打开模式：'r'、'w'、'a'、'rb'、'wb'（默认 'r'）。",
      "opt       table?   可选 {encoding = 'utf8'}。",
    },
    example = 'local f = assert(io.open("out.txt", "w"))\nf:print("hello %s", "xmake")\nf:close()',
    notes = {
      "读写完毕后请调用 f:close()；整文件读写推荐直接用 io.readfile / io.writefile。",
    },
  },
  ["io.openlock"] = {
    sig = "io.openlock(filepath: string) → FileLock?",
    desc = "打开文件锁对象，用于在多进程并行构建间互斥访问共享资源。",
    params = {
      "filepath  string  锁文件路径。",
    },
    example = 'local lock = io.openlock("build/.my.lock")\nlock:lock()\n-- 临界区操作\nlock:unlock()\nlock:close()',
    notes = {
      "支持 :lock()、:trylock()、:unlock()、:close()，防止并行构建写冲突。",
    },
  },
  ["io.print"] = {
    sig = "io.print(fmt: any, ...) → nil",
    desc = "向标准输出打印值或格式化文本并换行（支持自动展开 table）。",
    params = {
      "fmt  any  要输出的内容或格式化字符串。",
      "...  any  附加参数。",
    },
    example = 'io.print("items: %d", 3)',
    notes = {
      "不换行版本为 io.printf；常规脚本中可直接用全局 print。",
    },
  },
  ["io.printf"] = {
    sig = "io.printf(fmt: string, ...) → nil",
    desc = "向标准输出格式化打印文本（不自动换行）。",
    params = {
      "fmt  string  格式化字符串。",
      "...  any     格式化参数。",
    },
    example = 'io.printf("done: %s\\n", "ok")',
    notes = {
      "等价于全局 printf。",
    },
  },
  ["io.read"] = {
    sig = "io.read(fmt?: string, opt?: table) → string?",
    desc = "从标准输入（stdin）读取一行或指定格式的数据。",
    params = {
      "fmt  string?  读取格式：'*l'(一行，默认)、'*a'(全部)、'*n'(数字)。",
      "opt  table?   可选 {continuation = ...}。",
    },
    example = 'io.write("Continue? (y/n): ")\nlocal ans = io.read()',
    notes = {
      "常用于自定义 task 中的交互式用户输入。",
    },
  },
  ["io.readable"] = {
    sig = "io.readable() → boolean",
    desc = "判断标准输入（stdin）当前是否有可读数据（如来自管道重定向）。",
    params = {
      "返回  boolean  有可读输入返回 true。",
    },
    example = 'if io.readable() then print(io.read("*a")) end',
    notes = {
      "适合编写既支持命令行参数又支持管道输入的插件任务。",
    },
  },
  ["io.readfile"] = {
    sig = "io.readfile(filepath: string, opt?: table) → string?",
    desc = "一次性读取整个文件内容并返回字符串。",
    params = {
      "filepath  string  文件路径。",
      "opt       table?  可选 {encoding = 'utf8'|'binary', continuation = ...}。",
    },
    example = 'if os.isfile("VERSION") then\n    local ver = io.readfile("VERSION"):trim()\nend',
    notes = {
      "建议先用 os.isfile 确认文件存在；读取二进制文件请传 {encoding = \"binary\"}。",
    },
  },
  ["io.replace"] = {
    sig = "io.replace(filepath: string, pattern: string, replace: string, opt?: table) → string, integer",
    desc = "原地替换文件中的文本（常配合 {plain = true} 做安全字面量替换）。",
    params = {
      "filepath  string  目标文件路径。",
      "pattern   string  查找文本或 Lua 模式。",
      "replace   string  替换后的文本。",
      "opt       table?  可选 {plain = true, encoding = 'utf8'}。",
    },
    example = 'io.replace("CMakeLists.txt", "STATIC", "SHARED", {plain = true})',
    notes = {
      "在 package 的 on_install 中修补上游构建脚本时极为常用。",
    },
  },
  ["io.save"] = {
    sig = "io.save(filepath: string, object: any, opt?: table) → nil",
    desc = "将 Lua 表或基础值序列化持久化写入文件，可用 io.load 读回。",
    params = {
      "filepath  string  输出文件路径。",
      "object    any     要保存的 Lua 表/字符串/数字/布尔值。",
      "opt       table?  可选 {orderkeys = true, indent = true}。",
    },
    example = 'io.save("build/meta.lua", {version = "1.0", files = {"a.cpp"}})',
    notes = {
      "自动创建缺失父目录；orderkeys = true 可保证输出确定性。",
    },
  },
  ["io.stdfile"] = {
    sig = "io.stdfile(filepath: string) → File",
    desc = "获取与标准输入/输出/错误流对应的文件对象（'/dev/stdin' 等）。",
    params = {
      "filepath  string  '/dev/stdin' | '/dev/stdout' | '/dev/stderr'。",
    },
    example = 'local stdout = io.stdfile("/dev/stdout")',
    notes = {
      "底层流封装工具，常规输出请用 print / io.write。",
    },
  },
  ["io.tail"] = {
    sig = "io.tail(filepath: string, linecount?: integer, opt?: table) → nil",
    desc = "打印文本文件末尾指定行数的内容到终端。",
    params = {
      "filepath   string    文件路径。",
      "linecount  integer?  末尾行数，默认 10。",
      "opt        table?    可选 {encoding = 'utf8'}。",
    },
    example = 'io.tail("build/error.log", 30)',
    notes = {
      "查看文件开头请使用 io.cat。",
    },
  },
  ["io.write"] = {
    sig = "io.write(...) → nil",
    desc = "向标准输出原样写入一个或多个字符串（不做格式化且不换行）。",
    params = {
      "...  string  待写入文本段。",
    },
    example = 'io.write("hello", " ", "world\\n")',
    notes = {
      "写文件请用 io.writefile 或文件句柄的 file:write。",
    },
  },
  ["io.writefile"] = {
    sig = "io.writefile(filepath: string, data: string, opt?: table) → nil",
    desc = "一次性将字符串覆盖写入文件（自动创建父目录）。",
    params = {
      "filepath  string  目标文件路径。",
      "data      string  写入内容。",
      "opt       table?  可选 {encoding = 'utf8'|'binary'}。",
    },
    example = 'io.writefile("build/version.txt", "1.2.0\\n")',
    notes = {
      "写入二进制数据请传 {encoding = \"binary\"} 避免换行符转换。",
    },
  },

  -- path.*
  ["path.absolute"] = {
    sig = "path.absolute(p: string, rootdir?: string) → string",
    desc = "将相对路径转换为绝对路径。",
    params = {
      "p        string   待转换路径。",
      "rootdir  string?  基准根目录，默认为当前目录 os.curdir()。",
    },
    example = 'local abs = path.absolute("src/main.cpp", os.projectdir())',
    notes = {
      "若 p 已是绝对路径，则直接规范化后返回。",
    },
  },
  ["path.basename"] = {
    sig = "path.basename(p: string) → string",
    desc = "提取路径末尾的文件基名（去掉目录路径与最后一层扩展名）。",
    params = {
      "p  string  文件路径。",
    },
    example = 'local base = path.basename("src/main.cpp") -- "main"',
    notes = {
      "如需保留扩展名请用 path.filename；仅获取扩展名请用 path.extension。",
    },
  },
  ["path.cygwin"] = {
    sig = "path.cygwin(p: string) → string",
    desc = "将 Windows 路径转换为 Cygwin/MSYS 风格路径（如 C:\\a → /c/a）。",
    params = {
      "p  string  原始路径。",
    },
    example = 'local p = path.cygwin("C:\\\\work\\\\src")',
    notes = {
      "调用 MSYS/Cygwin 下的 bash 或 autotools 脚本时非常有用。",
    },
  },
  ["path.cygwin_path"] = {
    sig = "path.cygwin_path(p: string) → string",
    desc = "将 Cygwin/MSYS 风格路径（/c/... 或 /cygdrive/c/...）转回 Windows 路径。",
    params = {
      "p  string  Cygwin/MSYS 路径。",
    },
    example = 'local winp = path.cygwin_path("/c/Users/Admin")',
    notes = {
      "与 path.cygwin 方向相反。",
    },
  },
  ["path.directory"] = {
    sig = "path.directory(p: string, sep?: string) → string",
    desc = "返回路径的父目录部分（纯字符串处理，不访问或创建目录）。",
    params = {
      "p    string   输入路径。",
      "sep  string?  可选指定路径分隔符。",
    },
    example = 'local dir = path.directory(target:targetfile())',
    notes = {
      "无父目录时返回 '.'；提取文件名请用 path.filename。",
    },
  },
  ["path.envsep"] = {
    sig = "path.envsep() → string",
    desc = "返回当前平台的环境变量路径分隔符（Windows 为 ';'，Unix 为 ':'）。",
    params = {
      "返回  string  ';' 或 ':'。",
    },
    example = 'local sep = path.envsep()',
    notes = {
      "拆分或拼接 PATH 建议直接使用 path.splitenv / path.joinenv。",
    },
  },
  ["path.extension"] = {
    sig = "path.extension(p: string, level?: integer) → string",
    desc = "提取路径的文件扩展名（带点号，如 '.cpp'；无扩展名返回 ''）。",
    params = {
      "p      string    文件路径。",
      "level  integer?  提取层数（如 level = 2 可从 a.tar.gz 得到 '.tar.gz'）。",
    },
    example = 'local ext = path.extension("src/main.cpp") -- ".cpp"\nlocal ext2 = path.extension("a.tar.gz", 2) -- ".tar.gz"',
    notes = {
      "返回值包含前导点号 '.'。",
    },
  },
  ["path.filename"] = {
    sig = "path.filename(p: string, sep?: string) → string",
    desc = "提取路径末尾的文件名（保留扩展名）。",
    params = {
      "p    string   完整路径。",
      "sep  string?  可选自定义分隔符。",
    },
    example = 'local name = path.filename(target:targetfile())',
    notes = {
      "不含扩展名请用 path.basename；获取父目录请用 path.directory。",
    },
  },
  ["path.instance_of"] = {
    sig = "path.instance_of(p: any) → boolean",
    desc = "判断给定值是否为通过 path.new 创建的 Path 对象实例。",
    params = {
      "p  any  待检查对象。",
    },
    example = 'if path.instance_of(p) then print(p:str()) end',
    notes = {
      "普通路径字符串会返回 false。",
    },
  },
  ["path.is_absolute"] = {
    sig = "path.is_absolute(p: string) → boolean",
    desc = "判断给定路径是否为绝对路径。",
    params = {
      "p  string  路径字符串。",
    },
    example = 'if not path.is_absolute(p) then p = path.absolute(p) end',
    notes = {
      "兼容 Windows 盘符路径（C:/...）、UNC 路径以及 Unix 根路径（/...）。",
    },
  },
  ["path.islastsep"] = {
    sig = "path.islastsep(p: string) → boolean",
    desc = "判断路径末尾是否以路径分隔符（/ 或 \\）结尾。",
    params = {
      "p  string  路径字符串。",
    },
    example = 'if path.islastsep(p) then print("dir style path") end',
    notes = {
      "适合判断用户传入的目标路径是否显式按目录语义书写。",
    },
  },
  ["path.join"] = {
    sig = "path.join(p: string, ...) → string",
    desc = "按当前平台路径分隔符安全拼接多个路径段并自动去重斜杠。",
    params = {
      "p    string  起始路径段。",
      "...  string  后续子路径段。",
    },
    example = 'local file = path.join(os.projectdir(), "assets", "icon.png")',
    notes = {
      "比手动字符串拼接 '.. \"/\" ..' 更安全且跨平台。",
    },
  },
  ["path.joinenv"] = {
    sig = "path.joinenv(paths: string[], envsep?: string) → string",
    desc = "使用平台环境变量分隔符（; 或 :）将路径数组拼成环境变量字符串。",
    params = {
      "paths   string[]  路径列表。",
      "envsep  string?   可选自定义分隔符，默认为 path.envsep()。",
    },
    example = 'local path_env = path.joinenv({"/usr/local/bin", "/usr/bin"})',
    notes = {
      "逆操作为 path.splitenv。",
    },
  },
  ["path.new"] = {
    sig = "path.new(p: string, transform?: fun(p: string): string) → Path",
    desc = "构造面向对象的 Path 路径实例（可选自定义路径变换回调）。",
    params = {
      "p          string     原始路径字符串。",
      "transform  function?  可选格式化变换函数。",
    },
    example = 'local p = path.new("src/main.cpp")',
    notes = {
      "常用于需要携带自定义格式转换规则的路径参数传递。",
    },
  },
  ["path.normalize"] = {
    sig = "path.normalize(p: string) → string",
    desc = "规范化路径：折叠 '.' / '..'、去除多余分隔符并转为平台原生格式。",
    params = {
      "p  string  待规范化路径。",
    },
    example = 'local clean = path.normalize("src//core/../main.cpp")',
    notes = {
      "纯字符串处理，不解析磁盘上的符号链接。",
    },
  },
  ["path.pattern"] = {
    sig = "path.pattern(pattern: string) → string",
    desc = "将文件通配符（* / **）转换为等价的 Lua 模式表达式。",
    params = {
      "pattern  string  通配路径模式，如 'src/**.cpp'。",
    },
    example = 'local pat = path.pattern("src/*.cpp")\nif filepath:match(pat) then print("matched") end',
    notes = {
      "适合在自定义脚本中复用 Xmake 的通配路径匹配规则。",
    },
  },
  ["path.relative"] = {
    sig = "path.relative(p: string, rootdir?: string) → string",
    desc = "计算路径相对于指定基准目录的相对路径。",
    params = {
      "p        string   目标路径。",
      "rootdir  string?  基准目录，默认为当前目录 os.curdir()。",
    },
    example = 'local rel = path.relative(sourcefile, os.projectdir())',
    notes = {
      "在日志输出和生成工程文件时常用来缩短冗长绝对路径。",
    },
  },
  ["path.sep"] = {
    sig = "path.sep() → string",
    desc = "返回当前操作系统的路径分隔符（Windows 为 '\\\\'，Unix 为 '/'）。",
    params = {
      "返回  string  路径分隔符。",
    },
    example = 'local sep = path.sep()',
    notes = {
      "拼接路径推荐直接用 path.join()。",
    },
  },
  ["path.split"] = {
    sig = "path.split(p: string) → string[]",
    desc = "按路径分隔符将路径拆分为各级目录/文件名数组。",
    params = {
      "p  string  路径字符串。",
    },
    example = 'local parts = path.split("src/core/main.cpp") -- {"src", "core", "main.cpp"}',
    notes = {
      "反向拼接请用 path.join(table.unpack(parts))。",
    },
  },
  ["path.splitenv"] = {
    sig = "path.splitenv(env_path: string) → string[]",
    desc = "按平台环境变量分隔符（; 或 :）拆分 PATH 类环境变量为路径数组。",
    params = {
      "env_path  string  环境变量值字符串。",
    },
    example = 'local dirs = path.splitenv(os.getenv("PATH") or "")',
    notes = {
      "会自动忽略空项；反向合并请用 path.joinenv。",
    },
  },
  ["path.translate"] = {
    sig = "path.translate(p: string, opt?: table) → string",
    desc = "将路径分隔符转为当前平台风格并清理冗余斜杠（支持展开 ~ 家目录）。",
    params = {
      "p    string  原始路径。",
      "opt  table?  可选选项。",
    },
    example = 'local p = path.translate("~/projects/demo")',
    notes = {
      "比 path.normalize 多了 ~ 展开等平台规范化处理。",
    },
  },
  ["path.unix"] = {
    sig = "path.unix(p: string) → string",
    desc = "将路径中的所有反斜杠 '\\\\' 统一转为 Unix 正斜杠 '/'。",
    params = {
      "p  string  原始路径。",
    },
    example = 'local unixp = path.unix("src\\\\core\\\\app.cpp") -- "src/core/app.cpp"',
    notes = {
      "写入 JSON/CMake/compile_commands.json 或跨平台匹配前非常有用。",
    },
  },
}
