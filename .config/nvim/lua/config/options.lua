if vim.g.vscode then
  return
end

if not vim.g.simpler_scrollback then
  vim.g.simpler_scrollback = vim.env.SIMPLER_SCROLLBACK or "default"
end

if not vim.g.neovim_mode then
  vim.g.neovim_mode = vim.env.NEOVIM_MODE or "default"
end

if vim.g.simpler_scrollback == "deeznuts" then
  -- disable winbar entirely
  vim.opt.winbar = ""
  -- Disable the gutter
  vim.opt.signcolumn = "no"
  -- Disables the statusbar at the bottom
  vim.opt.laststatus = 0
  -- No colorcolumn in skitty
  vim.opt.colorcolumn = ""
end

-- Options are automatically loaded before lazy.nvim startup
-- Default options that are always set: https://github.com/LazyVim/LazyVim/blob/main/lua/lazyvim/config/options.lua
-- Add any additional options here
local opt = vim.opt

-- opt.conceallevel = 0 -- no hidden character
opt.clipboard = "unnamedplus"

-- enable modeline even in root, but keep safe
opt.modeline = true
opt.modelines = 1
opt.modelineexpr = false

opt.list = false -- 禁用显示不可见字符（比如 tab 展示成 >，比较丑陋）

-- disable auto format by default
vim.g.autoformat = false
-- diable diagnostic by default
vim.diagnostic.enable(false)

local root = require("util.root")
vim.g.root_spec = { root.detect_project_root, { ".git" }, "cwd" }

vim.g.maplocalleader = ","

-- 如果启用动画会导致 gg/G 可能无法移动到首行/尾行
vim.g.snacks_animate = false

-- 终端在别处（SSH / Orca / Rex）或本机没有系统剪贴板后端（X11 / Wayland / macOS pbcopy）
-- 时统一强制 OSC 52：把文本编码进终端输出流，由外层终端（Rex for Mac、Ghostty 等）
-- 写入宿主的系统剪贴板。否则 nvim 会选中 xclip/xsel，在无 DISPLAY 的 devcontainer 里报
-- "No provider"；Orca 自带 Xvfb 时更会静默写进 headless Xvfb。
-- Rex pane 注入 REX_BLOCK 与 TERM_PROGRAM=rex（实测），且 opt.clipboard=unnamedplus 会让
-- nvim 跳过 OSC 52 自动检测，所以必须显式指定。
local has_local_clipboard = (vim.env.DISPLAY or vim.env.WAYLAND_DISPLAY)
  or (vim.fn.has("macunix") == 1 and vim.fn.executable("pbcopy") == 1)
if vim.env.SSH_CONNECTION or vim.env.SSH_TTY or vim.env.TERM_PROGRAM == "Orca"
  or vim.env.REX_BLOCK or not has_local_clipboard then
  local function paste()
    return { vim.fn.split(vim.fn.getreg(""), "\n"), vim.fn.getregtype("") }
  end
  local osc52 = require("vim.ui.clipboard.osc52")
  vim.g.clipboard = {
    name = "OSC 52",
    copy = {
      ["+"] = osc52.copy("+"),
      ["*"] = osc52.copy("*"),
    },
    paste = {
      ["+"] = paste,
      ["*"] = paste,
    },
  }
end
