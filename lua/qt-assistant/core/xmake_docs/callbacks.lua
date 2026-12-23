-- Xmake 中文 API 文档：79 个 before_* / on_* / after_* 生命周期回调
local docs = {
  -- 特殊作用域回调（option / package / toolchain / task）
  before_check = {
    sig = "before_check(func: fun(option: Option)) → nil",
    desc = "在 option 自动检测（头文件/函数/代码片段）之前执行。",
    params = {
      "func  function  回调参数为 option 对象。",
    },
    example = 'before_check(function(option)\n    option:add("includedirs", "/opt/inc")\nend)',
    notes = {
      "适合在检测开始前动态补充选项的搜索路径或检测条件。",
    },
  },
  on_check = {
    sig = "on_check(func: fun(obj: Option|Package|Toolchain)) → nil",
    desc = "自定义 option、package 或 toolchain 的可用性检测逻辑。",
    params = {
      "func  function  option 返回/设置启用状态；package 失败可 raise；toolchain 返回是否可用。",
    },
    example = 'option("myopt")\n    on_check(function(option)\n        option:enable(os.isfile("LICENSE"))\n    end)\noption_end()',
    notes = {
      "在 option 中会覆盖默认自动检测；在 toolchain 中用于验证 SDK 是否存在。",
    },
  },
  after_check = {
    sig = "after_check(func: fun(option: Option)) → nil",
    desc = "在 option 检测完成后执行，可根据检测结果追加配置或提示。",
    params = {
      "func  function  回调参数为已完成检测的 option 对象。",
    },
    example = 'after_check(function(option)\n    if option:enabled() then option:add("defines", "HAS_OPT") end\nend)',
    notes = {
      "可用 option:enabled() 判断检测是否通过。",
    },
  },
  on_component = {
    sig = "on_component(name: string, func: fun(package: Package, component: Component)) → nil",
    desc = "在 package 中为指定组件配置独立的链接库、宏定义或依赖关系。",
    params = {
      "name  string    组件名（需先用 add_components 声明）。",
      "func  function  接收 (package, component)，通过 component:add() 配置。",
    },
    example = 'on_component("widgets", function(package, component)\n    component:add("links", "Qt6Widgets")\n    component:add("deps", "core")\nend)',
    notes = {
      "让使用方可通过 add_packages(\"pkg\", {components = {\"widgets\"}}) 按需链接。",
    },
  },
  on_download = {
    sig = "on_download(func: fun(package: Package, opt: table)) → nil",
    desc = "在 package 中覆写默认的源码下载与解压流程。",
    params = {
      "func  function  接收 (package, opt)，opt.sourcedir 为源码解压目标目录。",
    },
    example = 'on_download(function(package, opt)\n    os.cp("/local/sdk/*", opt.sourcedir)\nend)',
    notes = {
      "适合私有协议、认证下载或离线拷贝源码场景。",
    },
  },
  on_fetch = {
    sig = "on_fetch(func: fun(package: Package, opt: table): table?) → nil",
    desc = "在 package 中自定义查找系统已安装包的逻辑，命中则跳过源码编译。",
    params = {
      "func  function  返回 {links, linkdirs, includedirs, version} 或 nil。",
    },
    example = 'on_fetch(function(package, opt)\n    return package:find_package("pkgconfig::zlib", opt)\nend)',
    notes = {
      "可按平台限定重载，如 on_fetch(\"linux\", \"macosx\", function(...) end)。",
    },
  },
  on_source = {
    sig = "on_source(func: fun(package: Package)) → nil",
    desc = "在 package 中动态生成或延迟设置源码 URL、版本列表与校验值。",
    params = {
      "func  function  接收 package，可调用 package:add(\"urls\", ...) 等。",
    },
    example = 'on_source(function(package)\n    package:add("urls", "https://example.com/pkg.tar.gz")\nend)',
    notes = {
      "适合 URL 依赖平台/架构或需动态计算的包定义。",
    },
  },
  before_load = {
    sig = "before_load(func: fun(target: Target)) → nil",
    desc = "在 rule 加载阶段早于目标自身 on_load 之前执行。",
    params = {
      "func  function  接收应用了该规则的 target 对象。",
    },
    example = 'rule("my.rule")\n    before_load(function(target)\n        target:add("defines", "RULE_PRELOAD")\n    end)\nrule_end()',
    notes = {
      "确保规则注入的基础配置在目标 on_load 读取前已就绪。",
    },
  },
  on_load = {
    sig = "on_load(func: fun(obj: Target|Package|Toolchain)) → nil",
    desc = "加载 target / rule / package / toolchain 时执行，用于动态修改配置。",
    params = {
      "func  function  接收当前作用域对象（target/package/toolchain）。",
    },
    example = 'on_load(function(target)\n    target:add("defines", "APP_NAME=\\"" .. target:name() .. "\\"")\nend)',
    notes = {
      "可按平台过滤，如 on_load(\"windows\", fn)；避免在此生成每次构建都变化的宏以免破坏缓存。",
    },
  },
  after_load = {
    sig = "after_load(func: fun(target: Target)) → nil",
    desc = "在目标及其所有规则的 on_load 执行完毕后触发。",
    params = {
      "func  function  接收已加载完成的 target 对象。",
    },
    example = 'after_load(function(target)\n    print("loaded:", target:name(), target:kind())\nend)',
    notes = {
      "适合在全部依赖与规则配置汇总完成后做最终检查或微调。",
    },
  },
  on_run = {
    sig = "on_run(func: fun(target?: Target)) → nil",
    desc = "在 task 中定义任务主逻辑；在 target/rule 中覆写 xmake run 默认运行方式。",
    params = {
      "func  function  task 中无参；target/rule 中接收 target 对象。",
    },
    example = 'on_run(function(target)\n    os.execv(target:targetfile(), {"--help"})\nend)',
    notes = {
      "自定义 target 运行逻辑时，可在前后配合 before_run / after_run。",
    },
  },
}

-- 统一生成 target / rule 标准阶段回调（before_ / on_ / after_）
local stages = {
  config = {
    label = "配置阶段（xmake f / xmake config）",
    on_note = "在配置完成后执行，适合基于最终平台/工具链生成配置或做环境校验。",
    before_note = "在配置阶段主体执行前触发。",
    after_note = "在配置阶段完成后触发。",
    example_body = 'print("config:", target:name(), target:plat())',
  },
  prepare = {
    label = "构建准备阶段（早于编译，用于代码生成或预处理）",
    on_note = "覆写目标级 prepare 准备逻辑；常用于批量生成头文件或构建前检查。",
    before_note = "在目标准备阶段之前执行。",
    after_note = "在目标准备阶段完成后执行。",
    example_body = 'os.mkdir(target:autogendir())',
  },
  build = {
    label = "目标构建阶段（编译与链接）",
    on_note = "完全覆写目标构建动作，调用前请确认是否需要保留默认编译链接流程。",
    before_note = "在目标开始构建前执行，自定义生成文件时需自行处理增量判断。",
    after_note = "在目标构建完成后执行（即使未触发重编译也可能运行），常用于拷贝 DLL/资源。",
    example_body = 'print(target:targetfile())',
  },
  link = {
    label = "目标链接阶段（生成可执行文件或库产物）",
    on_note = "覆写默认链接逻辑，适合调用自定义链接器或打包工具。",
    before_note = "在所有目标文件编译完毕、开始链接之前执行。",
    after_note = "在链接生成目标产物之后执行（如签名、剥离符号或拷贝依赖）。",
    example_body = 'print("link:", target:targetfile())',
  },
  clean = {
    label = "清理阶段（xmake clean）",
    on_note = "覆写目标的默认清理逻辑。",
    before_note = "在清理目标产物之前执行。",
    after_note = "在清理目标产物之后执行，可顺带清理自定义缓存目录。",
    example_body = 'os.tryrm(target:autogendir())',
  },
  package = {
    label = "打包阶段（xmake package）",
    on_note = "覆写目标的默认打包逻辑。",
    before_note = "在执行目标打包之前触发。",
    after_note = "在目标打包完成后执行，可用于归档压缩或生成校验文件。",
    example_body = 'print("package:", target:packagedir())',
  },
  install = {
    label = "安装阶段（xmake install / package 安装）",
    on_note = "在 package 中定义包编译安装步骤；在 target/rule 中覆写默认安装逻辑。",
    before_note = "在执行目标安装之前触发。",
    after_note = "在安装完成后执行，适合基于 target:installdir() 部署运行库或插件。",
    example_body = 'print("installdir:", target:installdir())',
  },
  uninstall = {
    label = "卸载阶段（xmake uninstall）",
    on_note = "覆写目标的默认卸载逻辑。",
    before_note = "在卸载目标文件之前执行。",
    after_note = "在卸载完成后执行，可清理残留目录或注册信息。",
    example_body = 'print("uninstall:", target:installdir())',
  },
  run = {
    label = "运行阶段（xmake run）",
    on_note = "覆写目标默认运行逻辑。",
    before_note = "在启动目标程序之前执行（如准备测试数据或临时配置）。",
    after_note = "在目标程序退出后执行（如回收临时文件或汇总日志）。",
    example_body = 'print("run:", target:targetfile())',
  },
  test = {
    label = "测试阶段（xmake test / package 安装后自检）",
    on_note = "在 package 中编写安装验证测试；在 target/rule 中覆写测试执行逻辑。",
    before_note = "在运行目标测试用例之前执行。",
    after_note = "在目标测试用例执行完毕后触发。",
    example_body = 'print("test:", target:name())',
  },
}

local prefixes = {
  before = { verb = "之前", desc = "在%s之前执行自定义脚本。" },
  on = { verb = "时", desc = "自定义%s的执行逻辑（会覆盖默认行为）。" },
  after = { verb = "之后", desc = "在%s完成之后执行自定义脚本。" },
}

for stage, info in pairs(stages) do
  for prefix, pinfo in pairs(prefixes) do
    local name = prefix .. "_" .. stage
    if not docs[name] then
      local extra = info[prefix .. "_note"]
      local param_hint = (stage == "install" or stage == "test") and prefix == "on"
        and "func  function  target/rule 接收 (target[, opt])；package 接收 (package)。"
        or "func  function  回调参数为 target 对象（部分阶段附带 opt 表）。"
      docs[name] = {
        sig = name .. "(func: fun(target: Target, opt?: table)) → nil",
        desc = string.format(pinfo.desc, info.label),
        params = {
          param_hint,
          "plat  string?   可选前缀平台过滤，如 " .. name .. '("windows", fn)。',
        },
        example = name .. "(function(target)\n    " .. info.example_body .. "\nend)",
        notes = { extra },
      }
    end
  end
end

-- 单文件 / 批文件回调（*_build_file / *_build_files / *_prepare_file / *_prepare_files）
local file_stages = {
  build = { label = "编译", body_file = 'print("compile:", sourcefile)', body_files = 'print("batch:", sourcebatch.rulename)' },
  prepare = { label = "准备/预处理", body_file = 'print("prepare:", sourcefile)', body_files = 'print("prepare batch:", #sourcebatch.sourcefiles)' },
}
for stage, info in pairs(file_stages) do
  for prefix, pinfo in pairs(prefixes) do
    local single = prefix .. "_" .. stage .. "_file"
    docs[single] = {
      sig = single .. "(func: fun(target: Target, sourcefile: string, opt: table)) → nil",
      desc = string.format("在按单个源文件执行%s%s触发（常用于自定义 rule）。", info.label, pinfo.verb),
      params = {
        "target      Target  当前构建目标对象。",
        "sourcefile  string  当前处理的源文件路径。",
        "opt         table   进度与上下文选项（如 opt.progress）。",
      },
      example = single .. "(function(target, sourcefile, opt)\n    " .. info.body_file .. "\nend)",
      notes = {
        "按文件逐个触发；若需对整批同类文件一次性处理，请改用 " .. prefix .. "_" .. stage .. "_files。",
      },
    }

    local batch = prefix .. "_" .. stage .. "_files"
    docs[batch] = {
      sig = batch .. "(func: fun(target: Target, sourcebatch: table, opt: table)) → nil",
      desc = string.format("在按整批同类源文件执行%s%s触发（支持批量/并行调度）。", info.label, pinfo.verb),
      params = {
        "target       Target  当前构建目标对象。",
        "sourcebatch  table   源文件批次表（含 sourcefiles、objectfiles、rulename 等）。",
        "opt          table   构建上下文选项。",
      },
      example = batch .. "(function(target, sourcebatch, opt)\n    " .. info.body_files .. "\nend)",
      notes = {
        "配合 batchjobs 参数可实现高效并行编译或自定义代码生成。",
      },
    }
  end
end

-- 批量命令构建回调（*cmd / *cmd_file / *cmd_files，用于生成项目文件如 cmake/vs/ninja 等）
local cmd_stages = {
  preparecmd = { label = "准备阶段批命令", target_only = true },
  buildcmd = { label = "构建阶段批命令", target_only = true },
  linkcmd = { label = "链接阶段批命令", target_only = true },
  installcmd = { label = "安装阶段批命令", target_only = true },
  uninstallcmd = { label = "卸载阶段批命令", target_only = true },
}
for stage, info in pairs(cmd_stages) do
  for prefix, pinfo in pairs(prefixes) do
    local name = prefix .. "_" .. stage
    docs[name] = {
      sig = name .. "(func: fun(target: Target, batchcmds: BatchCmds, opt: table)) → nil",
      desc = string.format("在收集%s%s记录构建指令（不直接执行，兼容项目文件导出）。", info.label, pinfo.verb),
      params = {
        "target     Target     当前构建目标对象。",
        "batchcmds  BatchCmds  命令记录器（支持 :vrunv、:cp、:mkdir、:add_depfiles 等）。",
        "opt        table      构建上下文选项。",
      },
      example = name .. '(function(target, batchcmds, opt)\n    batchcmds:mkdir(target:autogendir())\nend)',
      notes = {
        "相比直接执行 os.run，使用 batchcmds 可同时支持 xmake 构建和 xmake project 导出 Ninja/VS/CMake。",
      },
    }
  end
end

local cmd_file_stages = {
  preparecmd = "准备阶段单文件/批文件批命令",
  buildcmd = "构建阶段单文件/批文件批命令",
}
for stage, label in pairs(cmd_file_stages) do
  for prefix, pinfo in pairs(prefixes) do
    local single = prefix .. "_" .. stage .. "_file"
    docs[single] = {
      sig = single .. "(func: fun(target: Target, batchcmds: BatchCmds, sourcefile: string, opt: table)) → nil",
      desc = string.format("按单个源文件收集%s（%s触发），兼容构建与工程导出。", label, pinfo.verb),
      params = {
        "target      Target     当前目标对象。",
        "batchcmds   BatchCmds  命令记录器（:compile / :vrunv / :add_depfiles 等）。",
        "sourcefile  string     当前源文件路径。",
      },
      example = single .. '(function(target, batchcmds, sourcefile, opt)\n    batchcmds:show_progress(opt.progress, "processing %s", sourcefile)\nend)',
      notes = {
        "适合在自定义 rule 中记录可导出到 Ninja/VS/CMake 的单文件构建命令。",
      },
    }

    local batch = prefix .. "_" .. stage .. "_files"
    docs[batch] = {
      sig = batch .. "(func: fun(target: Target, batchcmds: BatchCmds, sourcebatch: table, opt: table)) → nil",
      desc = string.format("按整批源文件收集%s（%s触发），兼容构建与工程导出。", label, pinfo.verb),
      params = {
        "target       Target     当前目标对象。",
        "batchcmds    BatchCmds  命令记录器。",
        "sourcebatch  table      同类源文件批次信息表。",
      },
      example = batch .. '(function(target, batchcmds, sourcebatch, opt)\n    for _, f in ipairs(sourcebatch.sourcefiles) do batchcmds:add_depfiles(f) end\nend)',
      notes = {
        "比 *_file 更适合需要一次性聚合整批输入文件的代码生成规则。",
      },
    }
  end
end

return docs
