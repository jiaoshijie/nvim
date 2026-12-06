local kit = require('kit')

vim.wo.conceallevel = 3
vim.wo.concealcursor = ""

vim.keymap.set('n', '<localleader>f', '/<++><cr>:nohl<cr>"_c4l', { buffer = true, silent = true })
vim.keymap.set('i', '<localleader>f', '<Esc>/<++><cr>:nohl<cr>"_c4l', { buffer = true })

local t_insert = function(args)
    local cols = tonumber(args.args)

    if cols == nil or cols < 1 then
        kit.echo_err_msg("The column must be a number and greater than 0")
        return
    end

    if vim.api.nvim_get_current_line() ~= "" then
        kit.echo_err_msg("The cursor must be on an empty line!!!")
        return
    end

    local content = '|' .. string.rep('<++>|', cols)
    local sep  = '|' .. string.rep('----|', cols)

    local curpos = vim.api.nvim_win_get_cursor(0)
    vim.api.nvim_buf_set_lines(0, curpos[1] - 1, curpos[1], false, { content, sep, content, content })
end

local command = vim.api.nvim_buf_create_user_command
command(0, "MdTabInsert", t_insert, { nargs = 1 })

vim.treesitter.start()
