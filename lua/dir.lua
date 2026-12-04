local kit = require("kit")
local fmt = string.format

-- NOTE: `:h dir`
local show_hidden = false
local dir_reload_keys = vim.api.nvim_replace_termcodes("<Plug>(nvim-dir-reload)",
    true, false, true)
local crcl = vim.keycode("<C-r><C-l>")
local cmd_get_cwd = vim.keycode("<C-r>=getcwd()<Cr>")

vim.api.nvim_create_autocmd('User', {
    pattern = 'DirReadPost',
    callback = function(_)
        if not show_hidden then
            vim.cmd([[silent keeppatterns g/^\./d _]])
        end
    end,
})

local toggle_hidden = function()
    show_hidden = not show_hidden
    vim.api.nvim_feedkeys(dir_reload_keys, "m", false)
end

local Dsh_lcfg = {
    background = true,
    close_stdin = true,
    on_output_hook_fn = kit.strip_common_ansi_escape_code,
    on_job_finished_hook_fn = function(ret_code)
        local constants = require("compile.constants")
        if ret_code == 0 then
            if vim.bo.filetype == "directory" then
                vim.api.nvim_feedkeys(dir_reload_keys, "m", false)
            end
        else
            kit.echo_info_msg(fmt("[directory.shell]: failed `%s`.",
                constants.get_err_msg(ret_code)))
        end
    end,
}
local compile_ok, compile = pcall(require, "compile")
local opts = { buffer = true, nowait = true }
vim.api.nvim_create_autocmd('FileType', {
    pattern = 'directory',
    callback = function(_)
        vim.bo.bufhidden = "delete"
        vim.bo.undolevels = -1
        vim.keymap.set('n', '<C-r>', '<Plug>(nvim-dir-reload)', opts)
        vim.keymap.set('n', 'gh', toggle_hidden, opts)

        if compile_ok then
            vim.api.nvim_buf_create_user_command(0, "Dsh", function(args)
                compile.compile(args.args, "[directory.shell]", Dsh_lcfg)
            end, { nargs = "+", complete = "shellcmdline" })
            vim.keymap.set('n', 'S', ":Dsh ", opts)
            vim.keymap.set('n', '%', ":Dsh touch ", opts)
            vim.keymap.set('n', 'd', ":Dsh mkdir ", opts)

            -- `vim.fn.shellescape` should be used, but i don't think it's really necessary.
            -- remove empty directory
            vim.keymap.set('n', 'D', fmt(":Dsh rmdir '%s'", crcl), opts)
            -- the dst path are not quoted, because neovim cmd completion doesn't work inside single quotes.
            vim.keymap.set('n', 'R',
                fmt(":Dsh mv '%s' %s/%s", crcl, cmd_get_cwd, crcl), opts)
        end
    end,
})

local dir_ns = vim.api.nvim_create_namespace('JSJ_builtin_dir_decoration_ns')
vim.api.nvim_set_decoration_provider(dir_ns, {
    on_win = function(_, _, buf)
        return vim.bo[buf].filetype == 'directory'
    end,
    on_range = function(_, _, buf, row)
        local dir = vim.api.nvim_buf_get_name(buf)
        local name = vim.api.nvim_buf_get_lines(buf, row, row + 1, true)[1]
        local path = vim.fs.joinpath(dir, (name:gsub('/$', '')))
        local stat = vim.uv.fs_lstat(path) or {}
        if stat.type == 'file'
            and bit.band(stat.mode, tonumber('111', 8)) ~= 0 then
            vim.api.nvim_buf_set_extmark(buf, dir_ns, row, 0, {
                hl_group = "directoryExe",
                end_col = -1,
                ephemeral = true,
            })
        end
        if stat.type == 'link' then
            local target = vim.uv.fs_readlink(path)
            local hl_group = target and 'directorySymLink' or "directorySymLinkBroken"

            if target then
                local lpath = target:sub(1, 1) == "/" and target or vim.fs.joinpath(dir, (target:gsub('/$', '')))
                if not vim.uv.fs_stat(lpath) then
                    hl_group = "directorySymLinkBroken"
                end
            end

            vim.api.nvim_buf_set_extmark(buf, dir_ns, row, 0, {
                virt_text = { { fmt('-> %s', target or "???"), hl_group } },
                virt_text_pos = 'eol',
                ephemeral = true,
            })
        end
        --- @diagnostic disable-next-line: return-type-mismatch
        return row + 1
    end,
})
