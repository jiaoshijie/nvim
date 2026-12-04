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

local split_by_pipe = function(line)
    local first_s, first_e = line:find("^%s*|")
    local last_s, _ = line:find("|%s*$")

    -- Not an valid table line
    if not first_s or not last_s or first_e == last_s
        or line:sub(last_s - 1, last_s - 1) == "\\" then
        return { line }
    end

    local fields = { line:sub(1, first_e) }
    local idx = first_e + 1

    while idx < #line do
        local s = string.find(line, "|", idx, true)
        if s == nil then break end

        -- No need to check whether the rest of s is nil,
        -- because of the first if-condition.
        -- There must be a valid | at the end of line.
        while line:sub(s - 1, s - 1) == "\\" do
            s = string.find(line, "|", s + 1, true)
        end

        table.insert(fields, vim.trim(line:sub(idx, s - 1)))
        table.insert(fields, "|")

        idx = s + 1
    end

    return fields
end

local t_align = function(line1, line2, how)
    require("align.kit").align(line1, line2, false, {
        split_delim_fn = split_by_pipe,
        format = "c1" .. how,
    })
end

local command = vim.api.nvim_buf_create_user_command
command(0, "MdTabInsert", t_insert, { nargs = 1 })
command(0, "MdTabAlign", function(args)
    t_align(args.line1, args.line2, "l1")
end, { nargs = 0, range = true })
command(0, "MdTabAlignRight", function(args)
    t_align(args.line1, args.line2, "r1")
end, { nargs = 0, range = true })
command(0, "MdTabAlignCenter", function(args)
    t_align(args.line1, args.line2, "")
end, { nargs = 0, range = true })

vim.treesitter.start()
