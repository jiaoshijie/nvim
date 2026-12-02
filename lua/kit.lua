local _M = {}
local o = vim.opt
local vf = vim.fn
local api = vim.api
local fmt = string.format

local ignore_patterns = {
    "*.bmp", "*.png", "*.jpg", "*.gif", "*.img",  -- images
    "*.iso", "*.zip", "*.7z", "*.rar", "*.gz", "*.tar", "*.gzip", "*.bz2", "*.tgz", "*.xz",  -- extract files
    "*.wav", "*.mp3",  -- audio files
    "*.mp4", "*.avi", "*.flv", "*.mkv", "*.swf", "*.srt",  -- video files
    "*.chm", "*.epub", "*.pdf", "*.mobi", "*.ttf",  -- binary text files
    "*.mdd", "*.mdx",  -- binary dictionary files
    "venv", "__pycache__", ".git",  -- directories
    "tags",  -- `ctags` generated file
    "GPATH", "GRTAGS", "GTAGS",  -- `GNU global` generated files
}

_M.v = {
    theme_transparent = true,

    -- ffmk plugin
    ffmk_ctrlp_func = nil,  --- @type fun(nil): nil
    ffmk_grep_word_func = nil,  --- @type fun(string): nil
    ffmk_grep_func = nil, --- @type fun(string): nil
    ffmk_ctags_func = nil,  --- @type fun(nil): nil

    -- onlysearch plugin
    onlysearch_query_arg = nil,  --- @type table

    -- built-in directory plugin
    dir_reload_keys = vim.api.nvim_replace_termcodes("<Plug>(nvim-dir-reload)", true, false, true),
    dir_show_hidden = false,
}

_M.echo_info_msg_no_hist = function(msg)
    vim.api.nvim_echo({ { msg } }, false, { err = false })
end

_M.echo_info_msg = function(msg)
    vim.api.nvim_echo({ { msg } }, true, { err = false })
end

_M.echo_err_msg = function(msg)
    vim.api.nvim_echo({ { msg } }, true, { err = true })
end

-- NOTE: args
--   cmd: the command that need to be execute as root user.
--   verbose: if true, print the `cmd` output, if false, ignore the `cmd` output
local sudo_exec = function(cmd, verbose)
    vf.inputsave() -- `:h input()`
    local password = vf.inputsecret("Password: ")
    vim.cmd("redraw")  -- clear the cmd line
    vf.inputrestore()

    if not password or #password == 0 then
        _M.echo_err_msg("Invaild password, sudo aborted")
        return false
    end

    -- NOTE: `sudo` flags explain
    --   -p '': overwrite the default prompt of sudo program to ''(empty string)
    --   -S: read the password from stdin and write the prompt to stderr instead of stdout
    local out = vf.system(fmt("sudo -p '' -S %s", cmd), password)
    if vim.v.shell_error ~= 0 then
        _M.echo_err_msg(out)
        return false
    end

    if verbose then print(out) end

    return true
end

_M.sudo_write = function()
    local tempfile = vf.tempname()
    local filepath = vf.expand('%')

    if not filepath or #filepath == 0 then
        _M.echo_err_msg("E32: No file name")
        return
    end

    -- NOTE: I think using `dd` should be ok.
    -- `bs=1048576` is equivalent to `bs=1M` for GNU dd or `bs=1m` for BSD dd
    -- Both `bs=1M` and `bs=1m` are non-POSIX
    local cmd = fmt("dd if=%s of=%s bs=1048576",
    vim.fn.shellescape(tempfile),
    vim.fn.shellescape(filepath))

    -- NOTE: no need to check error as this fails the entire function
    api.nvim_exec2(fmt("silent write! %s", tempfile), { output = false })
    if sudo_exec(cmd) then
        api.nvim_echo({{fmt([["%s" written]], filepath)}}, true, { verbose = false })
        vim.cmd("silent! edit!")
    end
    vf.delete(tempfile)
end

_M.set_indentation = function(is_space, width)
    o.expandtab = is_space  -- When expandtab is on, how many space a tab should represent
    o.shiftwidth = width  -- set the indent width
    o.tabstop = width  -- A single <tab> character '\t' should take how many normal character length
    o.softtabstop = width  -- When on, a <tab> press in the begin of the line is base on `shiftwidth`, not `tabstop` or `softtabstop`
end

_M.ts_enable = function(lang, regexp_syntax)
    if vim.treesitter.language.add(lang) then
        vim.treesitter.start(0, lang)
        if regexp_syntax then
            vim.bo.syntax = 'on'
        end
    end
end

local jsj_normal_hl = {}  -- after nvim startup, this variable will not be empty anymore
local theme_transparent_backup = function()
    jsj_normal_hl = {
        fg = vim.fn.synIDattr(vim.fn.hlID("Normal"), "fg", "gui"),
        bg = vim.fn.synIDattr(vim.fn.hlID("Normal"), "bg", "gui"),
        default = false,
    }
    if _M.v.theme_transparent then
        api.nvim_set_hl(0, "Normal", { fg = jsj_normal_hl.fg, bg = "NONE", default = false })
    end
end
_M.colorscheme_change_cb = function()
    theme_transparent_backup()

    if vim.g.colors_name == "jsj" then
        return
    end
    local link_t = {
        SignColumn = "LineNr",
        ColorColumn = "CursorLine",
        NormalFloat = "Normal",
        FloatBorder = "NonText",
        WinSeparator = "EndOfBuffer",
    }
    for k, v in pairs(link_t) do
        api.nvim_set_hl(0, k, { link = v, default = false })
    end
end
_M.toggle_theme_transparent = function()
    if vim.api.nvim_get_option_value("background", { scope = "global" }) ~= "dark" then
        _M.echo_info_msg("Only dark theme is supported to toggle theme transparent")
        return
    end

    if not _M.v.theme_transparent then
        _M.v.theme_transparent = true
        jsj_normal_hl = {
            fg = vf.synIDattr(vf.hlID("Normal"), "fg", "gui"),
            bg = vf.synIDattr(vf.hlID("Normal"), "bg", "gui"),
            default = false,
        }
        api.nvim_set_hl(0, "Normal", { fg = jsj_normal_hl.fg, bg = "NONE", default = false })
    else
        _M.v.theme_transparent = false
        api.nvim_set_hl(0, "Normal", jsj_normal_hl)
    end
end
_M.use_light_theme = function()
    _M.v.theme_transparent = false
    vim.opt.background = "light"
    vim.cmd.colorscheme("lunaperche")
end

_M.copy_file_path_lnum = function(flag, line)
    -- flag:
    --    't' : only file name
    --    nil : relative file path
    --    'p' : absoulte file path
    --    other: Error but no checking
    local path = flag and vf.expand("%:" .. flag) or vf.expand("%")
    if line then
        path = path .. ':' .. vim.fn.line('.')
    end
    if #path ~= 0 then
        vf.setreg('+', path)
        print("File Path Copied: " .. path)
    else
        _M.echo_err_msg("No file opened in this buffer!!!")
    end
end

_M.edit_my_todolist = function()
    if vim.fn.filereadable(vim.fn.expand("~/media/GDrive/todo.md")) == 1 then
        vim.cmd(":edit ~/media/GDrive/todo.md")
    else
        _M.echo_err_msg("File `~/media/GDrive/todo.md` doesn't exist or is not readable!!!")
    end
end

_M.clean_trailing_spaces_and_lines = function()
    local l, c = vf.line("."), vf.col(".")
    vim.cmd([[%s/\s\+$//ge]])
    vim.cmd([[%s/\(\n\)\+\%$//ge]])
    vf.cursor({ l, c })
    vim.cmd.nohlsearch()
end

-- quickfix list
_M.toggle_qf_list = function(listname, perfix)
    if #vf.filter(vf.getwininfo(), "v:val." .. listname) == 0 then
        xpcall(api.nvim_exec2, function()
            _M.echo_err_msg("Location List is Empty.")
        end, perfix .. "open", { output = false })
    else
        api.nvim_exec2(perfix .. "close", { output = false })
    end
end

--- @param arg table { find_files_cmd = nil, ignore_patterns = {} }
_M.find_files_cmd = function(arg)
    if type(arg) ~= "table" then
        print("WARN: kit.find_files_cmd `arg` is not a table!")
        return nil
    end
    -- NOTE: Assuming that `riggrep` have been installed
    if not arg.find_files_cmd then
        local cmd, ff
        if vim.fn.executable("fd") == 1 then
            cmd, ff = { "fd --color=never --type f --type l" }, "--exclude '%s'"
        else
            cmd, ff = { "rg --color=never --files" }, "-g '!%s'"
        end

        for _, val in ipairs(ignore_patterns) do
            table.insert(cmd, fmt(ff, val))
        end

        if type(arg.ignore_patterns) == "table" then
            for _, val in ipairs(arg.ignore_patterns) do
                table.insert(cmd, fmt(ff, val))
            end
        end

        arg.find_files_cmd = table.concat(cmd, ' ')
    end

    return arg.find_files_cmd
end

local surround_lhs = {
    ['"'] = '"', ["'"] = "'", ["`"] = "`",
    ["["] = "[", ["]"] = "[ ",
    ["("] = "(", [")"] = "( ", ["b"] = "(",
    ["{"] = "{", ["}"] = "{ ", ["B"] = "{",
    ["<"] = "<", [">"] = "< ",
}

local surround_rhs = {
    ['"'] = '"', ["'"] = "'", ["`"] = "`",
    ["["] = "]", ["]"] = " ]",
    ["("] = ")", [")"] = " )", ["b"] = ")",
    ["{"] = "}", ["}"] = " }", ["B"] = "}",
    ["<"] = ">", [">"] = " >",
}

-- delete change
_M.surround_dc = function(src, dst)
    local delete = dst == nil
    local del_ctrl, ins_ctrl, put_ctrl, move_ctrl  = "2i", "i", "P", ""
    local pat, cline, lpunct, rpunct
    local reg_old_val, cb_old_val

    if not delete then
        lpunct, rpunct = surround_lhs[dst], surround_rhs[dst]
        if surround_lhs[src] == lpunct then return end
    end

    if not surround_lhs[src] or (not delete and not lpunct) then
        _M.echo_info_msg_no_hist("surround: Invalid src or dst symbol")
        return
    end

    local cpos = vim.api.nvim_win_get_cursor(0)
    local m_p_spos = vim.api.nvim_buf_get_mark(0, "<")
    local m_p_epos = vim.api.nvim_buf_get_mark(0, ">")
    vim.cmd(fmt([[keepjumps normal! vi%s]], src))
    local m_spos = vim.api.nvim_buf_get_mark(0, "<")
    local m_epos = vim.api.nvim_buf_get_mark(0, ">")

    -- surround: Only support single line operation
    if m_spos[1] ~= m_epos[1] then goto recover end

    cline = vim.api.nvim_get_current_line()
    if #cline == m_epos[2] + 2 then
        ins_ctrl = "a"
        if delete then
            put_ctrl = "p"
        end
    end

    cb_old_val = vim.api.nvim_get_option_value("clipboard", { scope = "global" })
    vim.api.nvim_set_option_value("clipboard", "", { scope = "global" })

    src = src == "b" and "(" or src
    src = src == "B" and "{" or src
    if not src:match("[\"'`]") then
        del_ctrl = "a"
        if not delete and #lpunct > 1 then
            move_ctrl = "h"
        end
    end

    reg_old_val = vim.fn.getreg('"')
    vim.fn.setreg('"', "")
    vim.cmd([[keepjumps normal! di]] .. src)
    if #vim.fn.getreg('"') == 0 then goto recover end

    cpos = vim.api.nvim_win_get_cursor(0)
    if not delete then
        pat = fmt([["_d%s%s%s%s%s%s%s]],
            del_ctrl, src, ins_ctrl, lpunct, rpunct, move_ctrl, put_ctrl)
    else
        pat = fmt([["_d%s%s%s]], del_ctrl, src, put_ctrl)
    end
    vim.cmd([[keepjumps normal! ]] .. pat)

    ::recover::
    vim.fn.setreg('"', reg_old_val)
    vim.api.nvim_set_option_value("clipboard", cb_old_val, { scope = "global" })
    vim.api.nvim_win_set_cursor(0, cpos)
    vim.api.nvim_buf_set_mark(0, "<", m_p_spos[1], m_p_spos[2], {})
    vim.api.nvim_buf_set_mark(0, ">", m_p_epos[1], m_p_epos[2], {})
end

_M.lsp_on_attach = function(client, bufnr)
    -- NOTE: `h lsp-default`
    -- NOTE: `h diagnostic-defaults`
    -- `vim.diagnostic.setloclist` or `vim.diagnostic.setqflist`
    local opts = { silent = true, buffer = bufnr }

    vim.keymap.set("n", "K", function()
        vim.lsp.buf.hover({ border = "rounded" })
    end, opts)
    vim.keymap.set("i", "<C-k>", function()
        vim.lsp.buf.signature_help({ border = "rounded" })
    end, opts)

    if client.server_capabilities.completionProvider then
        vim.lsp.completion.enable(true, client.id, bufnr, { autotrigger = false })
    end

    -- NOTE: `:h lsp-semantic-highlight`
    if client.server_capabilities.semanticTokensProvider then
        -- Disable lsp highlight, treesitter is enough
        vim.lsp.semantic_tokens.enable(false, { bufnr = bufnr, client_id = client.id })
    end
end

return _M
