-- -------------------------------------------------------------------
-- Vim keys that stay in place on any keyboard layout: the langmap that `omniformis vim-keys` reads
-- from the layout's key codes. An open Neovim follows a change. (docs/keyboard.md)
-- -------------------------------------------------------------------
local keys_dir = (os.getenv("XDG_STATE_HOME") or os.getenv("HOME") .. "/.local/state") .. "/dotfiles-vim-keys"
local function vim_keys()
  local file = io.open(keys_dir .. "/langmap", "r")
  if file then
    vim.opt.langmap = file:read("a")
    file:close()
  end
end
vim_keys()
local keys_watch = vim.uv.new_fs_event()
if keys_watch and vim.uv.fs_stat(keys_dir) then
  keys_watch:start(keys_dir, {}, vim.schedule_wrap(function(_, name)
    if name == "langmap" then vim_keys() end
  end))
end

-- -------------------------------------------------------------------
-- Lazy.nvim & Theme Integration
-- -------------------------------------------------------------------
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not (vim.uv or vim.loop).fs_stat(lazypath) then
  vim.fn.system({
    "git",
    "clone",
    "--filter=blob:none",
    "https://github.com/folke/lazy.nvim.git",
    "--branch=stable",
    lazypath,
  })
end
vim.opt.rtp:prepend(lazypath)

require("lazy").setup({
  {
    "RRethy/nvim-base16",
    lazy = false,
    priority = 1000,
  }
})

local function source_matugen()
  local matugen_path = os.getenv("HOME") .. "/.config/nvim/generated.lua"
  local file, err = io.open(matugen_path, "r")
  if err == nil then
    dofile(matugen_path)
    io.close(file)
  end
end

source_matugen()
