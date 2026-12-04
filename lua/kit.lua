local _M = {}
local fmt = string.format

_M.v = {
    -- ffmk plugin
    ffmk_ctrlp_func = nil,  --- @type fun(nil): nil
    ffmk_grep_word_func = nil,  --- @type fun(string): nil
    ffmk_grep_func = nil, --- @type fun(string): nil
    ffmk_ctags_func = nil,  --- @type fun(nil): nil

    -- onlysearch plugin
    onlysearch_query_arg = nil,  --- @type table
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

local sudo_exec = function(cmd)
    vim.fn.inputsave() -- `:h input()`
    local password = vim.fn.inputsecret("Password: ")
    vim.cmd("redraw")  -- clear the cmd line
    vim.fn.inputrestore()

    if not password or #password == 0 then
        _M.echo_err_msg("Invaild password, sudo aborted")
        return false
    end

    -- NOTE: `sudo` flags explain
    --   -p '': overwrite the default prompt of sudo program to ''(empty string)
    --   -S: read the password from stdin and write the prompt to stderr instead of stdout
    local out = vim.fn.system(fmt("sudo -p '' -S %s", cmd), password)
    if vim.v.shell_error ~= 0 then
        _M.echo_err_msg(out)
        return false
    end

    return true
end

_M.sudo_write = function()
    local tempfile = vim.fn.tempname()
    local filepath = vim.fn.expand('%')

    if not filepath or #filepath == 0 then
        _M.echo_err_msg("E32: No file name")
        return
    end

    -- `bs=1048576` is equivalent to `bs=1M` for GNU dd or `bs=1m` for BSD dd
    -- Both `bs=1M` and `bs=1m` are non-POSIX
    local cmd = fmt("dd if=%s of=%s bs=1048576", vim.fn.shellescape(tempfile),
        vim.fn.shellescape(filepath))

    -- NOTE: no need to check error as this fails the entire function
    vim.api.nvim_exec2(fmt("silent write! %s", tempfile), { output = false })
    if sudo_exec(cmd) then
        _M.echo_info_msg(fmt([["%s" written]], filepath))
        vim.cmd("silent! edit!")
    end
    vim.fn.delete(tempfile)
end

_M.ts_enable = function(lang, regexp_syntax)
    -- Check whether a parser is available for `lang`
    -- This check is important for languages that don't have builitin parsers.
    if vim.treesitter.language.add(lang) then
        vim.treesitter.start(0, lang)
        if regexp_syntax then
            vim.bo.syntax = 'on'
        end
    end
end

_M.light_theme = function()
    vim.o.background = "light"
    vim.cmd.colorscheme("lunaperche")
end

--- @param flag string?
--  't' : only file name
--  nil : relative file path
--  'p' : absoulte file path
-- other: Error but no checking
_M.copy_file_path_lnum = function(flag, line)
    local path = flag and vim.fn.expand("%:" .. flag) or vim.fn.expand("%")
    if line then
        path = path .. ':' .. vim.fn.line('.')
    end
    if #path ~= 0 then
        vim.fn.setreg('+', path)
        _M.echo_info_msg_no_hist("File Path Copied: " .. path)
    else
        _M.echo_err_msg("No file opened in this buffer!!!")
    end
end

-- quickfix
_M.toggle_qf_list = function(listname, perfix)
    if #vim.fn.filter(vim.fn.getwininfo(), "v:val." .. listname) == 0 then
        xpcall(vim.api.nvim_exec2, function()
            _M.echo_err_msg("Location List is Empty.")
        end, perfix .. "open", { output = false })
    else
        vim.api.nvim_exec2(perfix .. "close", { output = false })
    end
end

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

--- @param arg table { find_files_cmd = nil, ignore_patterns = {} }
_M.find_files_cmd = function(arg)
    if type(arg) ~= "table" then
        _M.echo_err_msg("ERROR: kit.find_files_cmd `arg` is not a table!")
        return nil
    end
    -- NOTE: Assume that at least `riggrep` is installed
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

_M.lsp_on_attach = function(client, bufnr)
    -- NOTE: `h lsp-default`
    -- NOTE: `h diagnostic-defaults`
    -- `vim.diagnostic.setloclist` or `vim.diagnostic.setqflist`
    vim.keymap.set("i", "<C-k>", vim.lsp.buf.signature_help,
        { silent = true, buffer = bufnr })

    if client.server_capabilities.completionProvider then
        vim.lsp.completion.enable(true, client.id, bufnr,
            { autotrigger = false })
    end
end

_M.strip_common_ansi_escape_code = function(_, _, lines)
    return vim.tbl_map(function(line)
        return line:gsub('\27%[[0-9;]-[mK]', '')
    end, lines)
end

return _M
