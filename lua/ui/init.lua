local fmt = string.format
local kit = require("kit")

local lvars = {
    transparent = true,
    hl_group = nil,  --- @type table?
}

local sl_colors = {
    bg     = "#2c323c",
    bg_nc  = "#5c6370",

    black  = "#282c34",
    red    = "#e06c75",
    green  = "#98c379",
    yellow = "#e5c07b",
    blue   = "#61afef",
    purple = "#c678dd",
    cyan   = "#56b6c2",
    white  = "#abb2bf",

    gray   = "#3e4452",
    orange = "#d19a66",
}

local sl_highlights = {
    inactive = { fg = sl_colors.black, bg = sl_colors.bg_nc },

    icon_block = { fg = sl_colors.blue, bg = sl_colors.bg },
    icon_neovim = { fg = sl_colors.green, bg = sl_colors.bg },

    mode_normal = { fg = sl_colors.black, bg = sl_colors.green, bold = true },
    mode_insert = { fg = sl_colors.black, bg = sl_colors.blue, bold = true },
    mode_replace = { fg = sl_colors.black, bg = sl_colors.red, bold = true },
    mode_visual = { fg = sl_colors.black, bg = sl_colors.purple, bold = true },
    mode_command = { fg = sl_colors.black, bg = sl_colors.cyan, bold = true },

    file_name = { fg = sl_colors.yellow, bg = sl_colors.bg },
    file_stat = { fg = sl_colors.yellow, bg = sl_colors.red, bold = true },
    file_type = { fg = sl_colors.yellow, bg = sl_colors.bg, bold = true },
    file_format = { fg = sl_colors.white, bg = sl_colors.gray, bold = true },

    git_branch = { fg = sl_colors.black, bg = sl_colors.yellow },

    spell = { fg = sl_colors.black, bg = sl_colors.orange },
}

local hl = function(group, opts)
    opts.default = false
    vim.api.nvim_set_hl(0, group, opts)
end

local sl_hl = function()
    hl("StatusLine", { bg = sl_colors.bg })
    hl("StatusLineNC", { bg = sl_colors.bg_nc })
    hl("StatusLineTerm", { link = "StatusLine" })
    hl("StatusLineTermNC", { link = "StatusLineNC" })
    hl("WinBar", { link = "StatusLine" })
    hl("WinBarNC", { link = "StatusLineNC" })

    for hl_suffix, hl_val in pairs(sl_highlights) do
        hl(fmt("JSJ_statusline_%s", hl_suffix), hl_val)
    end
end

local hl_backup = function()
    lvars.hl_group = {
        fg = vim.fn.synIDattr(vim.fn.hlID("Normal"), "fg", "gui"),
        bg = vim.fn.synIDattr(vim.fn.hlID("Normal"), "bg", "gui"),
        default = false,
    }
end

local on_colorscheme_fn = function()
    sl_hl()

    if vim.o.background ~= "dark" then return end

    hl_backup()
    if lvars.transparent then
        vim.api.nvim_set_hl(0, "Normal", { fg = lvars.hl_group.fg, bg = "NONE", default = false })
    end

    if vim.g.colors_name == "jsj" then return end

    local link_t = {
        SignColumn = "LineNr",
        ColorColumn = "CursorLine",
        NormalFloat = "Normal",
        FloatBorder = "NonText",
        WinSeparator = "EndOfBuffer",
    }

    for k, v in pairs(link_t) do
        vim.api.nvim_set_hl(0, k, { link = v, default = false })
    end
end

local toggle_transparency = function()
    if vim.o.background ~= "dark" then
        kit.echo_info_msg("Only dark theme supportes toggling transparency")
        return
    end

    if lvars.transparent then
        vim.api.nvim_set_hl(0, "Normal", lvars.hl_group)
    else
        hl_backup()
        vim.api.nvim_set_hl(0, "Normal", { fg = lvars.hl_group.fg, bg = "NONE", default = false })
    end
    lvars.transparent = not lvars.transparent
end

local set = vim.o
set.title = true    -- update title
set.laststatus = 3  -- only show one statusline
set.colorcolumn = "79"
set.signcolumn = "no"
set.cursorline = true
set.list = true
set.listchars = "trail:·,tab:» ,extends:…,precedes:…"
set.termguicolors = true
set.winborder = "rounded"
set.pumblend = 2
set.pumborder = "rounded"
set.pumheight = 15
set.background = "dark"
set.showmode = false

local JSJ_ui_augroup = vim.api.nvim_create_augroup("JSJ_ui_augroup", { clear = true })
vim.api.nvim_create_autocmd("TextYankPost", {
    pattern = "*",
    group = JSJ_ui_augroup,
    callback = function() vim.hl.hl_op({ on_visual = false }) end,
})
vim.api.nvim_create_autocmd("ColorScheme", {
    group = JSJ_ui_augroup,
    pattern = "*",
    callback = on_colorscheme_fn,
})
vim.keymap.set("n", "<leader>tt", toggle_transparency, { silent = true })

vim.cmd.colorscheme("jsj")
-- NOTE: must be set after colorscheme
set.statusline = [[%!luaeval('require("ui.kit").statusline()')]]
set.winbar = [[%!luaeval('require("ui.kit").winbar()')]]
