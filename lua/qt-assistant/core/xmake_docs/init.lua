-- Xmake 全量中文 API 文档装配器
-- Qt Assistant 速查弹窗（K）展示 item.lines 前 8 行，按 Enter 查看完整详情。
local M = {}

local modules = {
  "qt-assistant.core.xmake_docs.project_flags",
  "qt-assistant.core.xmake_docs.project_settings",
  "qt-assistant.core.xmake_docs.callbacks",
  "qt-assistant.core.xmake_docs.target_methods",
  "qt-assistant.core.xmake_docs.stdlib_os",
  "qt-assistant.core.xmake_docs.stdlib_io_hash_path",
  "qt-assistant.core.xmake_docs.stdlib_string_table",
}

local cached_docs

function M.all()
  if cached_docs then
    return cached_docs
  end
  local merged = {}
  for _, mod in ipairs(modules) do
    for name, doc in pairs(require(mod)) do
      merged[name] = doc
    end
  end
  cached_docs = merged
  return merged
end

local function build_lines(doc, item)
  local lines = { doc.sig, doc.desc }
  if doc.params then
    for _, p in ipairs(doc.params) do
      lines[#lines + 1] = p
    end
  end
  if doc.example and doc.example ~= "" then
    for _, ex in ipairs(vim.split(doc.example, "\n", { plain = true })) do
      lines[#lines + 1] = ex
    end
  end

  local extra = {}
  if doc.notes then
    for _, note in ipairs(doc.notes) do
      extra[#extra + 1] = note
    end
  end
  if item.scopes and #item.scopes > 0 then
    extra[#extra + 1] = "适用范围  " .. table.concat(item.scopes, " / ")
  end
  if #extra > 0 then
    lines[#lines + 1] = ""
    for _, line in ipairs(extra) do
      lines[#lines + 1] = line
    end
  end
  return lines
end

function M.apply(groups)
  local docs = M.all()
  for label, items in pairs(groups) do
    if label:match("^Xmake") then
      for _, item in ipairs(items) do
        local doc = docs[item.name]
        if doc then
          item.description = doc.desc
          item.example = doc.example
          item.lines = build_lines(doc, item)
        end
      end
    end
  end
end

return M
