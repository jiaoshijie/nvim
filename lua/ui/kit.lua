local fmt = string.format

local modes = {
    ["n"] = { text = " NORMAL ", hl = "mode_normal" },
    ["i"] = { text = " INSERT ", hl = "mode_insert" },
    ["R"] = { text = " REPLACE ", hl = "mode_replace" },
    ["v"] = { text = " VISUAL ", hl = "mode_visual" },
    ["V"] = { text = " V-LINE ", hl = "mode_visual" },
    [""] = { text = " V-BLOCK ", hl = "mode_visual" },
    ["c"] = { text = " COMMAND ", hl = "mode_command" },
    ["s"] = { text = " SELECT ", hl = "mode_visual" },
    ["S"] = { text = " S-LINE ", hl = "mode_visual" },
    [""] = { text = " S-BLOCK ", hl = "mode_visual" },
    ["t"] = { text = " TERMINAL ", hl = "mode_command" },
}

local g_inactive = { text = "", hl = "inactive" }
local is_active = function()
    return vim.g.statusline_winid == vim.fn.win_getid()
end

local f_icon_block = function()
    return is_active() and { text = "█", hl = "icon_block" } or g_inactive
end

local f_icon_neovim = function()
    return is_active() and { text = "  ", hl = "icon_neovim" } or g_inactive
end

local f_mode = function()
    if not is_active() then return g_inactive end
    return modes[vim.fn.mode()] or modes['n']
end

local f_spell = function()
    if not is_active() then return g_inactive end
    return {
        text = vim.wo.spell and fmt(" SPELL[%s] ", vim.bo.spelllang) or "",
        hl = "spell",
    }
end

local f_file_name = function()
    if is_active() then return { text = "▊ %f ", hl = "file_name" } end
    return { text = " %F ", hl = "inactive" }
end

local f_file_pos = function()
    if not is_active() then return { text = " %v:%l/%L ", hl = "inactive" } end
    return { text = " %p%% ≡ %v:%l/%L ", hl = modes[vim.fn.mode()].hl }
end

local f_file_stat = function()
    local wfb = vim.wo.winfixbuf and "[WFB]" or ""
    return {
        hl = "file_stat",
        text = "%m%h%r" .. wfb,
    }
end

local f_file_type = function()
    return is_active() and { text = " %{&ft}", hl = "file_type" } or g_inactive
end

local f_file_format = function()
    local active = { text = " %{&fenc!=''?&fenc:&enc}[%{&ff}] ", hl = "file_format" }
    return is_active() and active or g_inactive
end

local f_git_branch = function()
    if not is_active() or vim.g.loaded_fugitive ~= 1 then return g_inactive end
    local branch = vim.fn['FugitiveStatusline']()
    return {
        text = #branch > 0 and fmt("  %s ", branch:sub(6, -3)) or "",
        hl = "git_branch",
    }
end

local f_diagnostic_stat = function()
    local winid = vim.g.statusline_winid

    if not vim.api.nvim_win_is_valid(winid) then return "" end
    local status = vim.diagnostic.status(vim.api.nvim_win_get_buf(winid))
    return #status > 0 and fmt(" [%s] ", status) or ""
end

local compile_loaded, compile = pcall(require, "compile")
local f_compile_stat = function()
    return compile_loaded and compile.statusline_str(vim.g.statusline_winid) or ""
end

local statusline = {
    f_icon_block, f_icon_neovim, f_mode, f_git_branch, f_spell, f_file_type,
    "%=", "%<",
    f_file_format, f_file_pos,
}

-- TODO: multicursor state. Does multicursor work globally, or per window, or per buffer?
local winbar = {
    "%<",
    f_file_name, f_file_stat,
    "%=",
    f_compile_stat, f_diagnostic_stat,
}

local sl_fmt = function(item)
    -- There are 3 possible types
    -- 1. item is string
    -- 2. item is function
    --   2.1 return value is string
    --   2.2 return value is table

    if type(item) == "string" then return item end
    assert(type(item) == "function")

    local ret = item()
    if type(ret) == "string" then return ret end
    assert(type(ret) == "table")

    return fmt("%%#JSJ_statusline_%s#%s%%*", ret.hl, ret.text)
end

return {
    statusline = function()
        return table.concat(vim.tbl_map(sl_fmt, statusline))
    end,
    winbar = function()
        return table.concat(vim.tbl_map(sl_fmt, winbar))
    end,
}
