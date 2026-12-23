-- Xmake 中文 API 文档：83 个 string.* / table.* 脚本库函数
return {
  -- string.*
  ["string.byte"] = {
    sig = "string.byte(s: string, i?: integer, j?: integer) → integer...",
    desc = "返回字符串中第 i 到第 j 个字节的 ASCII/数值编码。",
    params = {
      "s  string    源字符串。",
      "i  integer?  起始下标（默认 1，支持负数从末尾计数）。",
      "j  integer?  结束下标（默认等于 i）。",
    },
    example = 'local code = string.byte("A") -- 65',
    notes = {
      "逆操作为 string.char。",
    },
  },
  ["string.char"] = {
    sig = "string.char(...: integer) → string",
    desc = "将零个或多个字节数值（0~255）拼接转换为字符串。",
    params = {
      "...  integer  字节码序列。",
    },
    example = 'local s = string.char(65, 66, 67) -- "ABC"',
    notes = {
      "逆操作为 string.byte。",
    },
  },
  ["string.convert"] = {
    sig = "string.convert(str: string, from: string, to: string) → string",
    desc = "转换字符串的字符编码（如 GBK ↔ UTF-8 / UTF-16）。",
    params = {
      "str   string  原始字符串。",
      "from  string  源编码，如 'gbk'、'ansi'、'utf8'。",
      "to    string  目标编码，如 'utf8'、'utf16'。",
    },
    example = 'local u8 = string.convert(raw, "gbk", "utf8")',
    notes = {
      "处理 Windows 命令行本地编码输出时非常有用；文件整转请用 io.convert。",
    },
  },
  ["string.decode"] = {
    sig = "string.decode(str: string) → string",
    desc = "还原 string.encode 转义编码后的字符串（如 \\n / \\t / 十六进制转义）。",
    params = {
      "str  string  已编码字符串。",
    },
    example = 'local raw = string.decode("line1\\\\nline2")',
    notes = {
      "与 string.encode 配对使用。",
    },
  },
  ["string.deserialize"] = {
    sig = "string.deserialize(str: string) → any, string?",
    desc = "将 string.serialize 生成的文本反序列化还原为 Lua 表或值。",
    params = {
      "str  string  序列化字符串。",
    },
    example = 'local tbl = string.deserialize("{a = 1, b = 2}")',
    notes = {
      "失败时返回 (nil, errmsg)；若从文件读写可直接用 io.load / io.save。",
    },
  },
  ["string.dump"] = {
    sig = "string.dump(object: function, deflate?: boolean) → string",
    desc = "将 Lua 函数编译导出为二进制字节码字符串。",
    params = {
      "object   function  待导出的 Lua 函数。",
      "deflate  boolean?  是否剥离调试信息以减小体积。",
    },
    example = 'local bin = string.dump(function(x) return x + 1 end, true)',
    notes = {
      "不含 upvalue 的纯函数可安全序列化传递。",
    },
  },
  ["string.encode"] = {
    sig = "string.encode(str: string) → string",
    desc = "对字符串中的控制字符与特殊字符进行转义编码。",
    params = {
      "str  string  原始字符串。",
    },
    example = 'local safe = string.encode("a\\nb")',
    notes = {
      "逆操作为 string.decode。",
    },
  },
  ["string.endswith"] = {
    sig = "string.endswith(s: string, suffix: string, opt?: table) → boolean",
    desc = "判断字符串是否以指定后缀结尾（纯字面匹配）。",
    params = {
      "s       string  目标字符串。",
      "suffix  string  后缀字符串。",
    },
    example = 'if string.endswith(file, ".cpp") then print("C++") end',
    notes = {
      "支持方法语法 file:endswith(\".cpp\")；前缀判断请用 string.startswith。",
    },
  },
  ["string.find"] = {
    sig = "string.find(s: string, pattern: string, init?: integer, plain?: boolean) → integer?, integer?",
    desc = "在字符串中查找子串或 Lua 模式，返回起止位置及捕获组。",
    params = {
      "s        string    源字符串。",
      "pattern  string    查找子串或 Lua 模式。",
      "init     integer?  起始下标（默认 1）。",
      "plain    boolean?  传 true 关闭模式正则做纯文本查找。",
    },
    example = 'local i, j = string.find("hello-xmake", "xmake", 1, true)',
    notes = {
      "查找包含 - / . 等字符的普通子串时务必传 plain = true。",
    },
  },
  ["string.format"] = {
    sig = "string.format(fmt: string, ...) → string",
    desc = "按 printf 风格格式串（%s / %d / %x / %q 等）格式化生成字符串。",
    params = {
      "fmt  string  格式模板。",
      "...  any     待格式化参数。",
    },
    example = 'local msg = string.format("target=%s (%d files)", name, count)',
    notes = {
      "若格式化失败不希望抛异常，可使用 string.tryformat。",
    },
  },
  ["string.gmatch"] = {
    sig = "string.gmatch(s: string, pattern: string) → fun(): string...",
    desc = "返回一个迭代器，依次产出字符串中所有匹配指定 Lua 模式的捕获结果。",
    params = {
      "s        string  源字符串。",
      "pattern  string  Lua 模式表达式。",
    },
    example = 'for k, v in string.gmatch("a=1;b=2", "(%w+)=(%w+)") do\n    print(k, v)\nend',
    notes = {
      "适合解析键值对、版本号或逐词扫描文本。",
    },
  },
  ["string.gsub"] = {
    sig = "string.gsub(s: string, pattern: string, repl: string|table|function, n?: integer) → string, integer",
    desc = "按 Lua 模式全局替换字符串，返回替换后结果与替换次数。",
    params = {
      "s        string    源字符串。",
      "pattern  string    Lua 模式表达式。",
      "repl     any       替换文本、映射表或回调函数。",
      "n        integer?  可选最大替换次数。",
    },
    example = 'local out = string.gsub("v1.2.3", "%.", "_") -- "v1_2_3"',
    notes = {
      "纯字面量替换（避免转义正则字符）推荐用 string.replace(..., {plain = true})。",
    },
  },
  ["string.ipattern"] = {
    sig = "string.ipattern(pattern: string, brackets?: boolean) → string",
    desc = "将普通 Lua 模式转换为忽略英文字母大小写的模式（如 'a' → '[aA]'）。",
    params = {
      "pattern   string    原始模式字符串。",
      "brackets  boolean?  是否同时处理方括号内的字符类。",
    },
    example = 'local ok = "Release":match(string.ipattern("release"))',
    notes = {
      "适合编写大小写不敏感的路径或配置匹配。",
    },
  },
  ["string.lastof"] = {
    sig = "string.lastof(s: string, substr: string, plain?: boolean) → integer?",
    desc = "从右向左查找子串或模式在字符串中最后一次出现的起始位置。",
    params = {
      "s       string    源字符串。",
      "substr  string    待查找子串或模式。",
      "plain   boolean?  传 true 做纯字面查找。",
    },
    example = 'local idx = string.lastof("a.b.c", ".", true) -- 4',
    notes = {
      "未找到时返回 nil。",
    },
  },
  ["string.len"] = {
    sig = "string.len(s: string) → integer",
    desc = "返回字符串的字节长度（等价于 #s）。",
    params = {
      "s  string  输入字符串。",
    },
    example = 'local n = string.len("xmake") -- 5',
    notes = {
      "计算终端中文/宽字符显示宽度请使用 string.wcswidth。",
    },
  },
  ["string.levenshtein"] = {
    sig = "string.levenshtein(s1: string, s2: string, opt?: table) → integer",
    desc = "计算两个字符串之间的 Levenshtein 编辑距离（相似度估算）。",
    params = {
      "s1   string  字符串 1。",
      "s2   string  字符串 2。",
      "opt  table?  可选 {sub, ins, del} 权重配置。",
    },
    example = 'local dist = string.levenshtein("build", "biuld")',
    notes = {
      "常用于拼写纠错或命令/选项名模糊推荐。",
    },
  },
  ["string.lower"] = {
    sig = "string.lower(s: string) → string",
    desc = "将字符串中的英文字母全部转为小写。",
    params = {
      "s  string  输入字符串。",
    },
    example = 'local low = string.lower("Release") -- "release"',
    notes = {
      "转大写请用 string.upper。",
    },
  },
  ["string.ltrim"] = {
    sig = "string.ltrim(s: string, chars?: string) → string",
    desc = "去除字符串左侧（开头）的空白字符或指定字符集。",
    params = {
      "s      string   输入字符串。",
      "chars  string?  可选要移除的字符集合，默认空白字符。",
    },
    example = 'local s = string.ltrim("   hello") -- "hello"',
    notes = {
      "同时去除两端空白用 string.trim，仅去右侧用 string.rtrim。",
    },
  },
  ["string.match"] = {
    sig = "string.match(s: string, pattern: string, init?: integer) → string?...",
    desc = "按 Lua 模式匹配字符串，返回第一个匹配到的文本或捕获组。",
    params = {
      "s        string    源字符串。",
      "pattern  string    Lua 模式表达式。",
      "init     integer?  可选起始位置。",
    },
    example = 'local major, minor = string.match("Qt 6.8.1", "(%d+)%.(%d+)")',
    notes = {
      "遍历全部匹配请使用 string.gmatch。",
    },
  },
  ["string.pack"] = {
    sig = "string.pack(fmt: string, v1: any, ...) → string",
    desc = "按 Lua 5.3+ 二进制格式串将数值/字符串打包为紧凑二进制串。",
    params = {
      "fmt  string  打包格式，如 '<I4I2'（小端 4 字节 + 2 字节无符号整数）。",
      "v1   any     待打包值序列。",
    },
    example = 'local raw = string.pack("<I4", 0x12345678)',
    notes = {
      "解包用 string.unpack，计算打包字节长度用 string.packsize。",
    },
  },
  ["string.packsize"] = {
    sig = "string.packsize(fmt: string) → integer",
    desc = "返回指定固定长度 string.pack 格式串对应的总字节数。",
    params = {
      "fmt  string  不含变长字段的打包格式串。",
    },
    example = 'local n = string.packsize("<I4I2") -- 6',
    notes = {
      "配合 string.pack / string.unpack 解析二进制协议头。",
    },
  },
  ["string.rep"] = {
    sig = "string.rep(s: string, n: integer, sep?: string) → string",
    desc = "将字符串重复拼接 n 次（可选插入分隔符）。",
    params = {
      "s    string   基础字符串。",
      "n    integer  重复次数。",
      "sep  string?  可选重复项之间的分隔符。",
    },
    example = 'local line = string.rep("-", 40)',
    notes = {
      "n <= 0 时返回空字符串。",
    },
  },
  ["string.replace"] = {
    sig = "string.replace(s: string, pattern: string, repl: string, opt?: table) → string, integer",
    desc = "替换字符串中的匹配项，支持 {plain = true} 做纯字面替换。",
    params = {
      "s        string  源字符串。",
      "pattern  string  待查找文本或模式。",
      "repl     string  替换文本。",
      "opt      table?  可选 {plain = true}（强烈推荐用于普通文本替换）。",
    },
    example = 'local out = string.replace("a+b+c", "+", "-", {plain = true})',
    notes = {
      "相比 string.gsub，开启 plain = true 无需转义 %、-、.、+ 等字符。",
    },
  },
  ["string.reverse"] = {
    sig = "string.reverse(s: string) → string",
    desc = "按字节逆序翻转字符串。",
    params = {
      "s  string  输入字符串。",
    },
    example = 'local r = string.reverse("abc") -- "cba"',
    notes = {
      "按单字节翻转，不适合直接翻转含多字节 UTF-8 中文的字符串。",
    },
  },
  ["string.rtrim"] = {
    sig = "string.rtrim(s: string, chars?: string) → string",
    desc = "去除字符串右侧（末尾）的空白字符或指定字符集。",
    params = {
      "s      string   输入字符串。",
      "chars  string?  可选字符集，默认空白字符。",
    },
    example = 'local s = string.rtrim("hello/  ", "/ ") -- "hello"',
    notes = {
      "去两端空白请用 string.trim。",
    },
  },
  ["string.serialize"] = {
    sig = "string.serialize(object: any, opt?: table) → string, string?",
    desc = "将 Lua 表或基础值序列化为可读/可还原的 Lua 文本字符串。",
    params = {
      "object  any     待序列化的 Lua 值或表。",
      "opt     table?  可选 {indent = true, orderkeys = true, strip = false}。",
    },
    example = 'local text = string.serialize({name = "demo", ver = 1}, {indent = false})',
    notes = {
      "还原请用 string.deserialize；写入文件可直接用 io.save。",
    },
  },
  ["string.split"] = {
    sig = "string.split(s: string, sep: string, opt?: table) → string[]",
    desc = "按分隔符或模式将字符串拆分为字符串数组。",
    params = {
      "s    string  源字符串。",
      "sep  string  分隔符（如 ','、'%s+'）。",
      "opt  table?  可选 {plain = true, strict = false, limit = n}。",
    },
    example = 'local items = string.split("a,b,c", ",", {plain = true})',
    notes = {
      "strict = true 会保留空段；默认自动跳过空分段。",
    },
  },
  ["string.startswith"] = {
    sig = "string.startswith(s: string, prefix: string, opt?: table) → boolean",
    desc = "判断字符串是否以指定前缀开头（纯字面匹配）。",
    params = {
      "s       string  目标字符串。",
      "prefix  string  前缀字符串。",
    },
    example = 'if string.startswith(flag, "-D") then print("macro:", flag) end',
    notes = {
      "支持方法写法 flag:startswith(\"-D\")；后缀判断请用 string.endswith。",
    },
  },
  ["string.sub"] = {
    sig = "string.sub(s: string, i: integer, j?: integer) → string",
    desc = "截取字符串从第 i 到第 j 个字节的子串（1 基下标，支持负数）。",
    params = {
      "s  string    源字符串。",
      "i  integer   起始字节位置。",
      "j  integer?  结束字节位置（默认 -1 即末尾）。",
    },
    example = 'local body = string.sub("-DAPP=1", 3) -- "APP=1"',
    notes = {
      "索引基于字节位置而非 UTF-8 字符数。",
    },
  },
  ["string.trim"] = {
    sig = "string.trim(s: string, chars?: string) → string",
    desc = "去除字符串首尾两端的空白字符（换行/空格/制表符）或指定字符。",
    params = {
      "s      string   输入字符串。",
      "chars  string?  可选自定义剔除字符集。",
    },
    example = 'local ver = io.readfile("VERSION"):trim()',
    notes = {
      "读取外部命令输出或版本文件后最常用的清理方法。",
    },
  },
  ["string.tryformat"] = {
    sig = "string.tryformat(fmt: string, ...) → string?",
    desc = "安全版 string.format：格式串与参数不匹配时不抛异常，返回 nil。",
    params = {
      "fmt  string  格式字符串。",
      "...  any     格式化参数。",
    },
    example = 'local s = string.tryformat(user_fmt, val) or user_fmt',
    notes = {
      "适合格式化外部输入或可能自带 '%' 符号的日志模板。",
    },
  },
  ["string.unpack"] = {
    sig = "string.unpack(fmt: string, s: string, pos?: integer) → any..., integer",
    desc = "按格式串从二进制字符串解包出各个数值，并额外返回下一个读取位置。",
    params = {
      "fmt  string    解包格式串，同 string.pack。",
      "s    string    二进制字节串。",
      "pos  integer?  起始读取字节位置（默认 1）。",
    },
    example = 'local magic, next_pos = string.unpack("<I4", raw, 1)',
    notes = {
      "与 string.pack 配对用于解析二进制文件头或产物元数据。",
    },
  },
  ["string.upper"] = {
    sig = "string.upper(s: string) → string",
    desc = "将字符串中的英文字母全部转为大写。",
    params = {
      "s  string  输入字符串。",
    },
    example = 'local macro = string.upper("app_debug") -- "APP_DEBUG"',
    notes = {
      "转小写请用 string.lower。",
    },
  },
  ["string.vformat"] = {
    sig = "string.vformat(str: string, ...) → string",
    desc = "展开字符串中的 Xmake 内置变量（如 $(plat)、$(arch)、$(builddir)）并格式化。",
    params = {
      "str  string  含 $(var) 占位符的字符串。",
      "...  any     可选格式化参数。",
    },
    example = 'local out = string.vformat("$(builddir)/$(plat)/$(mode)")',
    notes = {
      "在脚本回调中手动展开配置变量语法的标准方法。",
    },
  },
  ["string.wcswidth"] = {
    sig = "string.wcswidth(s: string) → integer",
    desc = "计算 UTF-8 字符串在等宽终端中的实际显示列宽（中文计 2 列）。",
    params = {
      "s  string  UTF-8 字符串。",
    },
    example = 'local cols = string.wcswidth("中文AB") -- 6',
    notes = {
      "对齐包含中英文混排的终端表格时应使用此函数而非 #s。",
    },
  },
  ["string.wcwidth"] = {
    sig = "string.wcwidth(ch: integer) → integer",
    desc = "返回单个 Unicode 码点在终端中的显示宽度（0/1/2）。",
    params = {
      "ch  integer  Unicode 码点整数值。",
    },
    example = 'local w = string.wcwidth(0x4E2D) -- 2',
    notes = {
      "整段字符串请直接使用 string.wcswidth。",
    },
  },

  -- table.*
  ["table.append"] = {
    sig = "table.append(array: table, ...) → table",
    desc = "原地向数组末尾追加一个或多个元素并返回原数组。",
    params = {
      "array  table  目标数组。",
      "...    any    要追加的元素（忽略 nil）。",
    },
    example = 'local args = {"-O2"}\ntable.append(args, "-Wall", "-Wextra")',
    notes = {
      "比连续调用 table.insert 更紧凑；合并两个数组请用 table.join2。",
    },
  },
  ["table.clear"] = {
    sig = "table.clear(t: table) → nil",
    desc = "原地清空表中的所有键与数组元素（保留表引用本身）。",
    params = {
      "t  table  待清空的表。",
    },
    example = 'table.clear(cache)',
    notes = {
      "适合复用已有缓存表对象，减少 GC 分配。",
    },
  },
  ["table.clone"] = {
    sig = "table.clone(self: table, depth?: integer) → table",
    desc = "拷贝表并返回新表，可指定递归深拷贝层级。",
    params = {
      "self   table     源表。",
      "depth  integer?  克隆深度（默认 1 浅拷贝；传 math.huge 深度克隆）。",
    },
    example = 'local copy = table.clone(opts, 2)',
    notes = {
      "深度完整复制表也可使用 table.copy。",
    },
  },
  ["table.concat"] = {
    sig = "table.concat(list: string[], sep?: string, i?: integer, j?: integer) → string",
    desc = "用指定分隔符把字符串/数字数组拼接为一个字符串。",
    params = {
      "list  table     元素数组。",
      "sep   string?   分隔符（默认空串 ''）。",
      "i, j  integer?  可选起止下标范围。",
    },
    example = 'local line = table.concat({"a", "b", "c"}, ", ") -- "a, b, c"',
    notes = {
      "比循环使用 '..' 拼接字符串性能高得多。",
    },
  },
  ["table.contains"] = {
    sig = "table.contains(t: table, arg1: any, ...) → boolean",
    desc = "判断表中是否包含给定的任意一个值。",
    params = {
      "t     table  待查询数组或表。",
      "arg1  any    待查找值，可传多个（命中任一即返回 true）。",
    },
    example = 'if table.contains({"windows", "mingw"}, target:plat()) then print("win") end',
    notes = {
      "需要返回匹配位置时请使用 table.find / table.find_first。",
    },
  },
  ["table.copy"] = {
    sig = "table.copy(copied: table) → table",
    desc = "深拷贝整张表并返回一个独立副本。",
    params = {
      "copied  table  源表。",
    },
    example = 'local dup = table.copy(cfg)',
    notes = {
      "原地拷贝到已有目标表请用 table.copy2(dst, src)。",
    },
  },
  ["table.copy2"] = {
    sig = "table.copy2(self: table, copied: table) → table",
    desc = "将源表内容原地覆盖复制到已有目标表中。",
    params = {
      "self    table  目标表（原地修改）。",
      "copied  table  源表。",
    },
    example = 'table.copy2(dst, src)',
    notes = {
      "与 table.copy 的区别是不新建表，保持 self 引用不变。",
    },
  },
  ["table.create"] = {
    sig = "table.create(narr: integer, nrec?: integer) → table",
    desc = "预分配指定数组槽位与哈希槽位数量的空表（性能优化）。",
    params = {
      "narr  integer   预分配数组部分大小。",
      "nrec  integer?  预分配哈希部分大小（默认 0）。",
    },
    example = 'local buf = table.create(1024, 0)',
    notes = {
      "大循环构造数组前预分配可减少反复扩容。",
    },
  },
  ["table.empty"] = {
    sig = "table.empty(tbl: table) → boolean",
    desc = "判断表是否为空（同时检查数组部分与哈希键值对）。",
    params = {
      "tbl  table  待检查的表。",
    },
    example = 'if table.empty(opts) then print("no options") end',
    notes = {
      "对纯字典表也能准确判断（#dict 为 0 但表可能非空）。",
    },
  },
  ["table.find"] = {
    sig = "table.find(tbl: table, value: any) → table?",
    desc = "查找表中所有等于指定值的键/下标列表。",
    params = {
      "tbl    table  待查找的表。",
      "value  any    目标值。",
    },
    example = 'local keys = table.find({"a", "b", "a"}, "a") -- {1, 3}',
    notes = {
      "仅需首个匹配位置请用 table.find_first；按条件查找用 table.find_if。",
    },
  },
  ["table.find_first"] = {
    sig = "table.find_first(tbl: table, value: any) → any?",
    desc = "查找表中第一个等于指定值的键或下标，未找到返回 nil。",
    params = {
      "tbl    table  待查找的表。",
      "value  any    目标值。",
    },
    example = 'local idx = table.find_first({"debug", "release"}, "release") -- 2',
    notes = {
      "仅判断存在性可直接用 table.contains。",
    },
  },
  ["table.find_first_if"] = {
    sig = "table.find_first_if(tbl: table, pred: fun(k: any, v: any): boolean) → any?",
    desc = "返回第一个满足断言函数 pred(k, v) 的键或下标。",
    params = {
      "tbl   table     待遍历的表。",
      "pred  function  判断回调 pred(key, value) -> boolean。",
    },
    example = 'local idx = table.find_first_if(flags, function(_, v) return v:startswith("-O") end)',
    notes = {
      "注意回调参数顺序为 (key, value)。",
    },
  },
  ["table.find_if"] = {
    sig = "table.find_if(tbl: table, pred: fun(k: any, v: any): boolean) → table?",
    desc = "返回所有满足断言函数 pred(k, v) 的键/下标集合。",
    params = {
      "tbl   table     待遍历的表。",
      "pred  function  判断回调 pred(key, value) -> boolean。",
    },
    example = 'local hits = table.find_if(files, function(_, f) return f:endswith(".ui") end)',
    notes = {
      "仅找第一个请用 table.find_first_if。",
    },
  },
  ["table.getn"] = {
    sig = "table.getn(t: table) → integer",
    desc = "获取数组长度（兼容 Lua 5.1/LuaJIT 的旧接口，现代代码直接用 #t）。",
    params = {
      "t  table  数组表。",
    },
    example = 'local n = table.getn(list)',
    notes = {
      "新代码建议直接使用长度运算符 #list。",
    },
  },
  ["table.imap"] = {
    sig = "table.imap(arr: table, mapper: fun(i: integer, v: any): any) → table",
    desc = "按顺序对数组每个元素应用映射函数，返回新数组（nil 结果自动跳过）。",
    params = {
      "arr     table     源数组。",
      "mapper  function  映射回调 mapper(index, value) -> new_value。",
    },
    example = 'local names = table.imap(files, function(_, f) return path.filename(f) end)',
    notes = {
      "处理键值字典请用 table.map。",
    },
  },
  ["table.inherit"] = {
    sig = "table.inherit(...: table) → table",
    desc = "按顺序合并多张表并生成新表（浅层原型/字段继承，后者不覆盖前者已有键）。",
    params = {
      "...  table  待继承合并的表列表。",
    },
    example = 'local mod = table.inherit(base_mod)',
    notes = {
      "原地扩展已有表请用 table.inherit2(self, ...)。",
    },
  },
  ["table.inherit2"] = {
    sig = "table.inherit2(self: table, ...: table) → table",
    desc = "将其他表中的缺失字段原地继承补全到 self 表中。",
    params = {
      "self  table  目标表（原地修改）。",
      "...   table  父表列表。",
    },
    example = 'table.inherit2(my_opts, default_opts)',
    notes = {
      "适合为选项表填充默认值而不覆盖用户已传入的键。",
    },
  },
  ["table.insert"] = {
    sig = "table.insert(list: table, pos_or_val: any, value?: any) → nil",
    desc = "向数组末尾追加元素，或传入第二个位置参数在指定下标插入。",
    params = {
      "list        table    目标数组。",
      "pos_or_val  any      两参时为追加值；三参时为插入下标。",
      "value       any?     三参时为插入值。",
    },
    example = 'local args = {"build"}\ntable.insert(args, "app")',
    notes = {
      "批量追加多个值请用 table.append 或 table.join2。",
    },
  },
  ["table.is_array"] = {
    sig = "table.is_array(array: any) → boolean",
    desc = "判断给定值是否为纯顺序数组表。",
    params = {
      "array  any  待判断的值。",
    },
    example = 'if table.is_array(v) then print("array len:", #v) end',
    notes = {
      "判断键值字典表请用 table.is_dictionary。",
    },
  },
  ["table.is_dictionary"] = {
    sig = "table.is_dictionary(dict: any) → boolean",
    desc = "判断给定值是否为键值对字典表（非数组）。",
    params = {
      "dict  any  待判断的值。",
    },
    example = 'if table.is_dictionary(cfg) then print(cfg.key) end',
    notes = {
      "与 table.is_array 互补。",
    },
  },
  ["table.join"] = {
    sig = "table.join(...: any) → table",
    desc = "将多个数组、字典或单个值合并为一张新表（数组拼接、字典合并）。",
    params = {
      "...  any  任意数量的表或单值（自动忽略 nil）。",
    },
    example = 'local all = table.join({"a", "b"}, {"c"}, "d") -- {"a", "b", "c", "d"}',
    notes = {
      "不修改原表；原地合并到第一张表请用 table.join2。",
    },
  },
  ["table.join2"] = {
    sig = "table.join2(self: table, ...: any) → table",
    desc = "将多个数组、字典或单值原地合并到 self 表中并返回 self。",
    params = {
      "self  table  目标表（会被原地修改）。",
      "...   any    待并入的表或值。",
    },
    example = 'local flags = {"-Wall"}\ntable.join2(flags, extra_flags)',
    notes = {
      "若不希望深度展开嵌套表，请使用 table.shallow_join2。",
    },
  },
  ["table.keys"] = {
    sig = "table.keys(tbl: table) → any[]",
    desc = "提取表中所有键组成的数组（顺序不固定）。",
    params = {
      "tbl  table  输入表。",
    },
    example = 'local ks = table.keys({a = 1, b = 2})',
    notes = {
      "需要稳定排序的键列表请使用 table.orderkeys。",
    },
  },
  ["table.map"] = {
    sig = "table.map(tbl: table, mapper: fun(k: any, v: any): any) → table",
    desc = "对表的每个键值应用映射函数并生成新表（保留键名）。",
    params = {
      "tbl     table     源表。",
      "mapper  function  映射函数 mapper(key, value) -> new_value。",
    },
    example = 'local doubled = table.map({a = 1, b = 2}, function(_, v) return v * 2 end)',
    notes = {
      "纯数组顺序映射请用 table.imap。",
    },
  },
  ["table.maxn"] = {
    sig = "table.maxn(t: table) → integer",
    desc = "返回表中最大的正整数键（即使数组中间存在 nil 空洞）。",
    params = {
      "t  table  输入表。",
    },
    example = 'local m = table.maxn({[1] = "a", [5] = "e"}) -- 5',
    notes = {
      "稠密连续数组直接用 #t 即可。",
    },
  },
  ["table.move"] = {
    sig = "table.move(a1: table, f: integer, e: integer, t: integer, a2?: table) → table",
    desc = "将数组 a1[f..e] 范围内的元素批量移动到 a2[t..]（默认原地移动）。",
    params = {
      "a1   table    源数组。",
      "f,e  integer  源起止下标。",
      "t    integer  目标起始下标。",
      "a2   table?   目标数组，默认等于 a1。",
    },
    example = 'table.move(src, 1, #src, #dst + 1, dst)',
    notes = {
      "正确处理重叠区间的原地搬移。",
    },
  },
  ["table.new"] = {
    sig = "table.new(narr: integer, nrec?: integer) → table",
    desc = "LuaJIT 预分配表接口（同 table.create），预先分配数组与哈希容量。",
    params = {
      "narr  integer   预分配数组元素个数。",
      "nrec  integer?  预分配哈希键个数。",
    },
    example = 'local arr = table.new(128, 0)',
    notes = {
      "用于性能敏感循环中减少表扩容开销。",
    },
  },
  ["table.orderkeys"] = {
    sig = "table.orderkeys(tbl: table, callback?: fun(a: any, b: any): boolean) → any[], integer",
    desc = "返回按顺序排列的键数组及键总数（确保遍历结果可复现）。",
    params = {
      "tbl       table      输入表。",
      "callback  function?  可选排序比较函数，默认升序。",
    },
    example = 'for _, k in ipairs(table.orderkeys(configs)) do\n    print(k, configs[k])\nend',
    notes = {
      "直接键值对有序遍历请使用更简洁的 table.orderpairs(tbl)。",
    },
  },
  ["table.orderpairs"] = {
    sig = "table.orderpairs(t: table, callback?: fun(a: any, b: any): boolean) → fun(): any, any",
    desc = "按键排序后的确定性键值对迭代器（替代无序的 pairs）。",
    params = {
      "t         table      输入表。",
      "callback  function?  可选自定义键比较函数。",
    },
    example = 'for k, v in table.orderpairs(envs) do\n    print(k, v)\nend',
    notes = {
      "生成配置文件或日志输出时强烈推荐使用，保证构建结果确定性。",
    },
  },
  ["table.pack"] = {
    sig = "table.pack(...) → table",
    desc = "将可变参数打包为表，并在字段 .n 中记录真实参数个数（保留中间 nil）。",
    params = {
      "...  any  任意数量参数。",
    },
    example = 'local args = table.pack("a", nil, "c") -- args.n == 3',
    notes = {
      "还原请用 table.unpack(args, 1, args.n)。",
    },
  },
  ["table.remove"] = {
    sig = "table.remove(list: table, pos?: integer) → any",
    desc = "移除并返回数组中指定位置的元素（默认移除最后一个元素）。",
    params = {
      "list  table     目标数组。",
      "pos   integer?  移除下标（默认 #list）。",
    },
    example = 'local last = table.remove(args)',
    notes = {
      "按条件批量删除元素请使用 table.remove_if。",
    },
  },
  ["table.remove_if"] = {
    sig = "table.remove_if(tbl: table, pred: fun(k: any, v: any): boolean) → table",
    desc = "原地移除表中所有满足 pred(k, v) 的元素并返回该表。",
    params = {
      "tbl   table     待过滤的表（数组或字典）。",
      "pred  function  返回 true 表示移除该项，参数为 (key, value)。",
    },
    example = 'table.remove_if(flags, function(_, f) return f == "-Werror" end)',
    notes = {
      "在数组中移除时会自动前移后续元素保持连续。",
    },
  },
  ["table.reverse"] = {
    sig = "table.reverse(arr: table) → table",
    desc = "返回元素顺序反转后的新数组。",
    params = {
      "arr  table  源数组。",
    },
    example = 'local rev = table.reverse({1, 2, 3}) -- {3, 2, 1}',
    notes = {
      "不修改原数组。",
    },
  },
  ["table.reverse_unique"] = {
    sig = "table.reverse_unique(array: table, barrier?: fun(v: any): boolean) → table",
    desc = "从后向前去重（保留最后一次出现的元素），常用于链接库列表去重。",
    params = {
      "array    table      待去重数组。",
      "barrier  function?  可选屏障判断函数，跨屏障不去重。",
    },
    example = 'local libs = table.reverse_unique({"a", "b", "a"}) -- {"b", "a"}',
    notes = {
      "静态库链接中底层库应靠后，保留最后出现项可防止破坏链接顺序；保留首次出现请用 table.unique。",
    },
  },
  ["table.shallow_join"] = {
    sig = "table.shallow_join(...: any) → table",
    desc = "浅合并多个数组/字典为新表（不深度拷贝子表元素）。",
    params = {
      "...  any  待合并的表或值。",
    },
    example = 'local list = table.shallow_join(a, b)',
    notes = {
      "比 table.join 更快，适合元素为对象引用或只读表的场景。",
    },
  },
  ["table.shallow_join2"] = {
    sig = "table.shallow_join2(self: table, ...: any) → table",
    desc = "原地浅合并多个数组/字典到 self 表中。",
    params = {
      "self  table  目标表。",
      "...   any    待并入的表或值。",
    },
    example = 'table.shallow_join2(result, batch)',
    notes = {
      "对应 table.shallow_join 的原地修改版本。",
    },
  },
  ["table.slice"] = {
    sig = "table.slice(self: table, first?: integer, last?: integer, step?: integer) → table",
    desc = "截取数组指定区间与步长的子切片并返回新数组。",
    params = {
      "self   table     源数组。",
      "first  integer?  起始下标（默认 1）。",
      "last   integer?  结束下标（默认 #self）。",
      "step   integer?  步长（默认 1）。",
    },
    example = 'local sub = table.slice({"a", "b", "c", "d"}, 2, 3) -- {"b", "c"}',
    notes = {
      "不修改原数组。",
    },
  },
  ["table.sort"] = {
    sig = "table.sort(list: table, comp?: fun(a: any, b: any): boolean) → nil",
    desc = "原地对数组元素进行排序（默认升序）。",
    params = {
      "list  table      待排序数组。",
      "comp  function?  可选比较函数 comp(a, b)，a 排在 b 前时返回 true。",
    },
    example = 'table.sort(names)\ntable.sort(nums, function(a, b) return a > b end)',
    notes = {
      "自定义比较函数必须满足严格弱序（a == b 时返回 false）。",
    },
  },
  ["table.swap"] = {
    sig = "table.swap(array: table, i: integer, j: integer) → table",
    desc = "原地交换数组中下标 i 和 j 对应的两个元素。",
    params = {
      "array  table    目标数组。",
      "i, j   integer  待交换的两个下标。",
    },
    example = 'table.swap(arr, 1, 2)',
    notes = {
      "直接修改原数组并返回该数组。",
    },
  },
  ["table.to_array"] = {
    sig = "table.to_array(iterator: function, state?: any, var?: any) → table",
    desc = "将迭代器产出的所有项收集转换为普通数组。",
    params = {
      "iterator  function  Lua 迭代器函数（如 string.gmatch / io.lines）。",
    },
    example = 'local words = table.to_array(string.gmatch("a b c", "%S+"))',
    notes = {
      "适合把单次遍历迭代器转为可随机访问或排序的数组。",
    },
  },
  ["table.unique"] = {
    sig = "table.unique(array: table, barrier?: fun(v: any): boolean) → table",
    desc = "按出现顺序对数组去重（保留首次出现的元素）并返回新数组。",
    params = {
      "array    table      源数组。",
      "barrier  function?  可选屏障函数，遇到屏障值时分段独立去重。",
    },
    example = 'local dirs = table.unique({"inc", "src", "inc"}) -- {"inc", "src"}',
    notes = {
      "若需保留最后一次出现（如链接库顺序），请用 table.reverse_unique。",
    },
  },
  ["table.unpack"] = {
    sig = "table.unpack(list: table, i?: integer, j?: integer) → any...",
    desc = "将数组元素展开为多个返回值（支持可选起止范围）。",
    params = {
      "list  table     数组表。",
      "i, j  integer?  起止下标，默认 1 到 #list。",
    },
    example = 'local a, b = table.unpack({"hello", "world"})',
    notes = {
      "配合可变参数函数（如 path.join(table.unpack(parts))）非常方便。",
    },
  },
  ["table.unwrap"] = {
    sig = "table.unwrap(array: any) → any",
    desc = "若数组仅含单个元素则拆包返回该元素，否则原样返回。",
    params = {
      "array  any  待解包值（通常为单元素数组）。",
    },
    example = 'local v = table.unwrap({"only"}) -- "only"',
    notes = {
      "常与 table.wrap 成对用于统一处理单值/多值配置项。",
    },
  },
  ["table.values"] = {
    sig = "table.values(tbl: table) → any[]",
    desc = "提取表中所有值组成的数组。",
    params = {
      "tbl  table  输入表。",
    },
    example = 'local vals = table.values({a = 10, b = 20})',
    notes = {
      "提取所有键请用 table.keys / table.orderkeys。",
    },
  },
  ["table.wrap"] = {
    sig = "table.wrap(value: any) → table",
    desc = "将任意值包装为数组（nil → {}，单值 → {value}，已是数组则原样返回）。",
    params = {
      "value  any  单值、数组或 nil。",
    },
    example = 'for _, f in ipairs(table.wrap(target:get("defines"))) do\n    print(f)\nend',
    notes = {
      "遍历 target:get(...) 返回值时的必备惯用法（避免单值与数组类型分支）。",
    },
  },
  ["table.wrap_lock"] = {
    sig = "table.wrap_lock(value: table) → table",
    desc = "给表打上防展开标记，使 table.wrap / table.join 将其视为整体单值而不拆开。",
    params = {
      "value  table  需要整体保护的子表。",
    },
    example = 'local item = table.wrap_lock({1, 2})\nlocal list = table.wrap(item) -- {{1, 2}}',
    notes = {
      "解除标记请用 table.wrap_unlock。",
    },
  },
  ["table.wrap_unlock"] = {
    sig = "table.wrap_unlock(value: table) → table",
    desc = "移除 table.wrap_lock 在表上设置的防展开标记。",
    params = {
      "value  table  先前锁定过的表。",
    },
    example = 'table.wrap_unlock(item)',
    notes = {
      "与 table.wrap_lock 配对使用。",
    },
  },
}
