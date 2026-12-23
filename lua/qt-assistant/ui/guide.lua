local guide_topics = { "start", "custom", "xmake", "cmake", "ps1", "versions", "debug", "faq" }

local M = {topics = guide_topics, titles = {}}
local file = vim.fn.fnamemodify(debug.getinfo(1, "S").source:sub(2), ":p:h:h:h:h") .. "/docs/QtGuide.md"
for _, line in ipairs(vim.fn.filereadable(file) == 1 and vim.fn.readfile(file) or {}) do
  local k,title = line:match("^## (%w+) (.+)")
  if k then M.titles[k] = title end
end
function M.open(topic)
  topic = topic or ""

  if vim.fn.filereadable(file) ~= 1 then
    return vim.notify("未找到指南 " .. file, vim.log.levels.ERROR)
  end
  local lines = vim.fn.readfile(file)
  local sections = { [""] = 1 }
  for i, line in ipairs(lines) do
    local key = line:match("^## (%w+) ")
    if key then sections[key] = i end
  end
  local function jump(key)
    vim.api.nvim_win_set_cursor(0, { sections[key], 0 })
    vim.cmd("normal! zt")
  end
  if not sections[topic] then
    return vim.notify("可用章节 " .. table.concat(guide_topics, ", "), vim.log.levels.WARN)
  end
  if not vim.b.qt_guide then
    local panel = require("qt-assistant.ui.panel")
    local origin = vim.api.nvim_get_current_win()
    local win = panel.open("guide","Qt Assistant · 使用指南","Enter 章节   gg 目录   / 搜索   yc 复制   Esc 返回")
    vim.b.qt_guide = true
    vim.bo.buftype, vim.bo.bufhidden, vim.bo.swapfile = "nofile", "wipe", false
    vim.bo.filetype = "markdown"
    vim.wo[win].spell = false
    vim.wo.foldenable, vim.wo.wrap = false, true
    local function close()
      vim.api.nvim_win_close(win,true)
      if vim.api.nvim_win_is_valid(origin) then vim.api.nvim_set_current_win(origin) end
    end
    vim.keymap.set("n","q",close,{buffer=true})
    vim.keymap.set("n","<Esc>",close,{buffer=true})
    vim.keymap.set("n", "yc", function()
      local first
      for i,line in ipairs(lines) do
        if line:match("^```") then
          if first then
            if vim.fn.line(".") >= first and vim.fn.line(".") <= i then
              vim.fn.setreg('"', vim.list_slice(lines, first + 1, i - 1), "l")
              return vim.notify("已复制代码块，可用 p 粘贴")
            end
            first = nil
          else
            first = i
          end
        end
      end
      vim.notify("请将光标移到代码块内")
    end, { buffer = true })
    local function follow()
      local key = vim.api.nvim_get_current_line():match("^%- `(%w+)`")
      if key and sections[key] then jump(key) end
    end
    vim.keymap.set("n","<CR>",follow,{buffer=true})
    vim.keymap.set("n","<LeftMouse>",function() panel.click(win,follow) end,{buffer=true})
  end
  vim.bo.modifiable = true
  vim.api.nvim_buf_set_lines(0, 0, -1, false, lines)
  vim.bo.modifiable = false
  jump(topic)
end

return M
