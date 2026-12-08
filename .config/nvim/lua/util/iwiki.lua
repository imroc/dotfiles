---@diagnostic disable: undefined-global
-- Used for sync markdown file to tencent iwiki (tencent internal wiki platform)
local M = {}

local buffer = require("util.buffer")
local job = require("util.job")

local cmd = "iwiki"

-- 图片下载相关
local image_cache_dir = vim.fn.stdpath("cache") .. "/iwiki/images"
local downloading = {} -- 正在下载的 attachment id 集合
-- 缓存文件后缀必须与真实格式一致：snacks.nvim 按扩展名决定是否用 magick 转 PNG，
-- 且 image.util.dim() 会校验 PNG 魔数；把 SVG 存成 .png 会在 hover 时直接 assert 报错。
local image_exts = { "png", "svg", "jpg", "jpeg", "gif", "webp" }
local svg_render_tried = {} -- 避免对无 Chrome 的环境反复尝试截图

--- 读文件头识别图片真实格式
---@param path string
---@return string|nil
local function detect_image_ext(path)
  local fd = io.open(path, "rb")
  if not fd then
    return nil
  end
  local head = fd:read(256) or ""
  fd:close()
  if head:sub(1, 8) == "\137PNG\r\n\26\n" then
    return "png"
  elseif head:sub(1, 3) == "\255\216\255" then
    return "jpg"
  elseif head:sub(1, 4) == "GIF8" then
    return "gif"
  elseif head:sub(1, 4) == "RIFF" and head:sub(9, 12) == "WEBP" then
    return "webp"
  elseif head:find("<svg", 1, true) or head:find("<?xml", 1, true) then
    return "svg"
  end
  return nil
end

-- iWiki 可编辑 drawio 附件的显示图是 SVG，文字放在 <foreignObject> 的 HTML 里、
-- 颜色用 CSS light-dark()：magick 与 librsvg 都渲染不了（magick 直接报错、rsvg 丢文字）。
-- 只有浏览器能画全，所以下载 SVG 后顺带用 headless Chrome 截一份真 PNG 给 snacks 用。
local chrome_candidates = {
  "chromium",
  "chromium-browser",
  "google-chrome",
  "google-chrome-stable",
  "/Applications/Google Chrome.app/Contents/MacOS/Google Chrome",
}

local function find_chrome()
  for _, c in ipairs(chrome_candidates) do
    if vim.fn.executable(c) == 1 then
      return c
    end
  end
  return nil
end

--- 读 SVG 根标签的宽高，用来定截图的窗口尺寸
---@param path string
---@return number|nil, number|nil
local function svg_size(path)
  local fd = io.open(path, "r")
  if not fd then
    return nil, nil
  end
  -- drawio 的 <svg> 把整个 mxfile 塞进 content 属性，根标签可达 20KB+
  local head = fd:read(65536) or ""
  fd:close()
  local w = tonumber(head:match('width="([%d%.]+)'))
  local h = tonumber(head:match('height="([%d%.]+)'))
  if w and h then
    return math.floor(w), math.floor(h)
  end
  return nil, nil
end

--- SVG → PNG 的截图命令（无可用 Chrome 或读不到尺寸时返回 nil）
---@param svg string
---@param png string
---@return string[]|nil
local function svg_to_png_cmd(svg, png)
  local chrome = find_chrome()
  local w, h = svg_size(svg)
  if not chrome or not w then
    return nil
  end
  return {
    chrome,
    "--headless",
    "--no-sandbox",
    "--disable-gpu",
    "--disable-dev-shm-usage",
    "--hide-scrollbars",
    "--force-device-scale-factor=2",
    "--window-size=" .. w .. "," .. h,
    "--screenshot=" .. png,
    "file://" .. svg,
  }
end

function M.is_iwiki()
  local dir = vim.fn.expand("%:p:h")
  return vim.fn.filereadable(dir .. "/iwiki.json") == 1
end


--- 从当前文件的 iwiki.json 获取文档 ID
--- @return string|nil doc_id
function M.get_doc_id()
  local file_path = buffer.absolute_path()
  local name = vim.fn.fnamemodify(file_path, ":t:r")
  local json_file = vim.fn.expand("%:p:h") .. "/iwiki.json"
  if vim.fn.filereadable(json_file) ~= 1 then
    return nil
  end
  local content = table.concat(vim.fn.readfile(json_file), "")
  local ok, data = pcall(vim.fn.json_decode, content)
  if not ok or type(data) ~= "table" then
    return nil
  end
  local doc_id = data[name]
  if not doc_id then
    -- 全角 ／ 转回 / 再查一次
    local converted = name:gsub("／", "/")
    doc_id = data[converted]
  end
  return doc_id and tostring(doc_id) or nil
end

local function save_iwiki_impl(force)
  local file_path = buffer.absolute_path()
  local extra = force and " --force" or ""
  job.run_script(cmd .. ' save "' .. file_path .. '"' .. extra, {
    on_exit = function(j, code, signal)
      if code == 0 then
        vim.notify("Successfully synced to iwiki")
      else
        local result = j:stderr_result()
        if next(result) == nil then
          result = j:result()
        end
        if next(result) ~= nil then
          local msg = table.concat(result, "\n")
          vim.notify(msg, vim.log.levels.ERROR)
        end
      end
    end,
  })
end

function M.save_iwiki()
  save_iwiki_impl(false)
end

function M.save_iwiki_force()
  save_iwiki_impl(true)
end

function M.open_iwiki()
  local file_path = buffer.absolute_path()

  -- SSH 环境：远程获取文档 URL，通过 mac-bridge 让 Mac 打开浏览器
  local mac_bridge = require("util.mac_bridge")
  if mac_bridge.available() then
    local result = vim.fn.system({ cmd, "url", file_path })
    if vim.v.shell_error == 0 and result ~= "" then
      local url = result:gsub("%s+$", "")
      mac_bridge.send("url", { url = url })
      vim.notify("已在 Mac 打开: " .. url)
    else
      vim.notify("无法获取文档 URL", vim.log.levels.ERROR)
    end
    return
  end

  -- 本地环境：iwiki open 直接用 macOS open 打开
  job.run_script(cmd .. ' open "' .. file_path .. '"')
end

function M.open_iwiki_cmux()
  local file_path = buffer.absolute_path()
  local cmux = require("util.cmux")
  local Job = require("plenary.job")
  local result, code = Job:new({
    command = cmd,
    args = { "url", file_path },
  }):sync()
  if code == 0 and result and next(result) ~= nil then
    cmux.open_browser(result[1], { same_pane = true })
    -- 等页面加载后关闭侧边栏(Cmd+Opt+,)和 TOC(Opt+[)
    vim.defer_fn(function()
      vim.fn.jobstart({
        "osascript",
        "-e",
        'tell application "System Events" to tell process "cmux" to keystroke "," using {command down, option down}',
      })
      vim.defer_fn(function()
        vim.fn.jobstart({
          "osascript",
          "-e",
          'tell application "System Events" to tell process "cmux" to keystroke "[" using {option down}',
        })
      end, 800)
    end, 2000)
  else
    vim.notify("无法获取文档 URL", vim.log.levels.ERROR)
  end
end

function M.insert_image()
  local file_path = buffer.absolute_path()
  local register = vim.v.register

  -- SSH 环境：通过 mac-bridge 回调 Mac 上传剪贴板图片
  local mac_bridge = require("util.mac_bridge")
  if mac_bridge.available() then
    local doc_id = M.get_doc_id()
    if not doc_id then
      vim.notify("无法获取 iwiki 文档 ID（当前文件不在 iwiki 目录？）", vim.log.levels.ERROR)
      return
    end
    vim.notify("正在上传图片到 iwiki...")
    local result = mac_bridge.send_sync("iwiki_image", { doc_id = doc_id })
    if result and result.ok then
      vim.notify("图片已上传并复制到 Mac 剪贴板")
    else
      local err = (result and result.error) or "未知错误"
      vim.notify("上传失败: " .. err, vim.log.levels.ERROR)
    end
    return
  end

  -- 本地环境：直接调用 iwiki upload（原逻辑）
  vim.notify("uploading image to iwiki...")
  local Job = require("plenary.job")
  Job:new({
    command = cmd,
    args = { "upload", file_path },
    on_exit = vim.schedule_wrap(function(j, code)
      local result = j:result()
      local msg = (result and next(result) ~= nil) and table.concat(result, "\n") or ""

      if code == 0 then
        if msg ~= "" then
          vim.notify("successfully upload image to iwiki")
          vim.fn.setreg(register, msg)
        else
          vim.notify("empty result", vim.log.levels.WARN)
        end
      else
        local stderr = j:stderr_result()
        local err_msg = (stderr and next(stderr) ~= nil) and table.concat(stderr, "\n") or msg
        vim.notify("failed to upload image to iwiki: " .. err_msg, vim.log.levels.ERROR)
      end
    end),
  }):start()
end

function M.copy_url()
  local file_path = buffer.absolute_path()
  local Job = require("plenary.job")
  local result, code = Job:new({
    command = cmd,
    args = { "url", file_path },
  }):sync()

  if code == 0 and result and next(result) ~= nil then
    local url = result[1]
    vim.fn.setreg("+", url)
    vim.notify("Copied: " .. url)
  else
    local msg = (result and next(result) ~= nil) and table.concat(result, "\n") or "无法获取文档 URL"
    vim.notify(msg, vim.log.levels.ERROR)
  end
end

--- 从 URL 中提取 attachmentid
---@param src string
---@return string|nil
function M.extract_attachment_id(src)
  return src:match("attachmentid=(%d+)")
end

--- 检查是否是 iwiki 图片 URL
---@param src string
---@return boolean
function M.is_iwiki_image(src)
  return src:match("/tencent/api/attachments/s3/url%?attachmentid=%d+") ~= nil
end

--- 获取缓存文件路径（可指定真实格式后缀，默认 .png）
---@param id string
---@param ext? string
---@return string
function M.get_image_cache_path(id, ext)
  return image_cache_dir .. "/" .. id .. "." .. (ext or "png")
end

--- 把 SVG 渲染成真 PNG（snacks 只认 PNG；失败时保留 .svg 让它自己尝试 magick）
---@param id string
---@param svg string
---@param on_done? fun() 渲染完成回调（传则异步，不传则同步等待）
function M.render_svg_png(id, svg, on_done)
  local png = M.get_image_cache_path(id)
  if vim.fn.filereadable(png) == 1 and detect_image_ext(png) == "png" then
    if on_done then
      on_done()
    end
    return
  end
  local argv = svg_to_png_cmd(svg, png)
  if not argv then
    if on_done then
      on_done()
    end
    return
  end
  local function done(code)
    if code ~= 0 then
      vim.fn.delete(png)
    end
    if on_done then
      vim.schedule(on_done)
    end
  end
  if on_done then
    vim.system(argv, {}, function(result)
      done(result.code)
    end)
  else
    done(vim.system(argv):wait().code)
  end
end

--- 返回 snacks 应使用的缓存路径（后缀与内容一致，优先真 PNG）
--- 顺带自愈历史脏缓存：早期一律存成 .png，内容若其实是 SVG 则改名并重渲染一份真 PNG
---@param id string
---@return string|nil
function M.get_cached_image_path(id)
  local png = M.get_image_cache_path(id)
  if vim.fn.filereadable(png) == 1 then
    local ext = detect_image_ext(png)
    if ext and ext ~= "png" then
      local src = M.get_image_cache_path(id, ext)
      if vim.fn.rename(png, src) == 0 then
        svg_render_tried[id] = true
        M.render_svg_png(id, src)
        if vim.fn.filereadable(png) == 1 then
          return png
        end
        return src
      end
    end
    return png
  end
  for _, ext in ipairs(image_exts) do
    local path = M.get_image_cache_path(id, ext)
    if vim.fn.filereadable(path) == 1 then
      -- 只有 .svg 的存量缓存（Chrome 曾经不可用 / 早期改名遗留）补一份真 PNG
      if ext == "svg" and not svg_render_tried[id] then
        svg_render_tried[id] = true
        M.render_svg_png(id, path)
        if vim.fn.filereadable(png) == 1 then
          return png
        end
      end
      return path
    end
  end
  return nil
end

--- 检查缓存是否存在
---@param id string
---@return boolean
function M.image_cache_exists(id)
  return M.get_cached_image_path(id) ~= nil
end

--- 把刚下载的临时文件按真实格式落到缓存目录
---@param id string
---@param tmp string
---@return string|nil 缓存路径
function M.cache_download(id, tmp)
  local ext = detect_image_ext(tmp)
  if not ext then
    vim.fn.delete(tmp)
    return nil
  end
  local target = M.get_image_cache_path(id, ext)
  if vim.fn.rename(tmp, target) ~= 0 then
    vim.fn.delete(tmp)
    return nil
  end
  return target
end

--- 同步下载（markdown-preview 打开前预热缓存用）
---@param id string
---@return string|nil
function M.download_image_sync(id)
  local cached = M.get_cached_image_path(id)
  if cached then
    return cached
  end
  vim.fn.mkdir(image_cache_dir, "p")
  local tmp = image_cache_dir .. "/" .. id .. ".download"
  local result = vim.system({ cmd, "download", id, tmp }):wait()
  if result.code ~= 0 then
    vim.fn.delete(tmp)
    return nil
  end
  local path = M.cache_download(id, tmp)
  if path and path:match("%.svg$") then
    M.render_svg_png(id, path)
  end
  return M.get_cached_image_path(id)
end

--- 异步下载图片
---@param id string
---@param on_done? fun() 下载完成回调
function M.download_image_async(id, on_done)
  if downloading[id] or M.get_cached_image_path(id) then
    return
  end

  -- 确保缓存目录存在
  vim.fn.mkdir(image_cache_dir, "p")

  downloading[id] = true
  local tmp = image_cache_dir .. "/" .. id .. ".download"

  vim.system({ cmd, "download", id, tmp }, { text = true }, function(result)
    vim.schedule(function()
      downloading[id] = nil
      if result.code ~= 0 then
        vim.fn.delete(tmp)
        return
      end
      local path = M.cache_download(id, tmp)
      if not path then
        return
      end
      if path:match("%.svg$") then
        M.render_svg_png(id, path, on_done)
      elseif on_done then
        on_done()
      end
    end)
  end)
end

--- 解析 iwiki 图片路径（供 snacks.nvim resolve 配置使用）
---@param file string 当前文件路径
---@param src string 图片 src
---@return string|nil 返回本地缓存路径，或 nil 表示不处理
function M.resolve_image(file, src)
  if not M.is_iwiki_image(src) then
    return nil
  end

  local id = M.extract_attachment_id(src)
  if not id then
    return nil
  end

  local cached = M.get_cached_image_path(id)
  if cached then
    return cached
  end

  -- 异步下载，完成后刷新当前 buffer 的图片
  M.download_image_async(id, function()
    -- 触发 snacks image 重新渲染
    local buf = vim.fn.bufnr(file)
    if buf ~= -1 and vim.api.nvim_buf_is_valid(buf) then
      vim.api.nvim_buf_call(buf, function()
        vim.cmd("doautocmd FileType")
      end)
    end
  end)

  -- 返回一个占位路径（文件还不存在，snacks 会跳过；下载完成后刷新再取真实后缀）
  return M.get_image_cache_path(id)
end

return M
