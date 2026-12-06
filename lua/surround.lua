local fmt = string.format
local esc = vim.keycode("<Esc>")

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

-- delete and change
local surround_dc = function(delete)
    local ok, src, dst
    local del_ctrl, ins_ctrl, put_ctrl, move_ctrl  = "2i", "i", "P", ""
    local pat, cline, lpunct, rpunct
    local cpos, m_spos, m_epos
    local reg_old_val, cb_old_val, m_old_spos, m_old_epos

    ok, src = pcall(vim.fn.getcharstr)
    if not ok or src == esc then return end

    if not delete then
        ok, dst = pcall(vim.fn.getcharstr)
        if not ok or dst == esc then return end

        lpunct, rpunct = surround_lhs[dst], surround_rhs[dst]
        if surround_lhs[src] == lpunct then return end
    end

    -- surround: Invalid src or dst symbol
    if not surround_lhs[src] or (not delete and not lpunct) then return end

    cpos = vim.api.nvim_win_get_cursor(0)
    if not src:match("[\"'`]") then
        m_old_spos = vim.api.nvim_buf_get_mark(0, "<")
        m_old_epos = vim.api.nvim_buf_get_mark(0, ">")
        vim.cmd(fmt([[keepjumps normal! va%s]], src))
        vim.api.nvim_win_set_cursor(0, cpos)
        m_spos = vim.api.nvim_buf_get_mark(0, "<")
        m_epos = vim.api.nvim_buf_get_mark(0, ">")
        -- surround: Only support single line operation
        if m_spos[1] ~= m_epos[1] or cpos[1] ~= m_spos[1] then goto recover1 end

        del_ctrl = "a"
    end

    cb_old_val = vim.api.nvim_get_option_value("clipboard", { scope = "global" })
    vim.api.nvim_set_option_value("clipboard", "", { scope = "global" })
    reg_old_val = vim.fn.getreginfo('"')
    vim.fn.setreg('"', "")

    vim.cmd([[keepjumps normal! di]] .. src)
    if #vim.fn.getreg('"') == 0 then goto recover2 end

    cpos = vim.api.nvim_win_get_cursor(0)
    cline = vim.api.nvim_get_current_line()
    if #cline == cpos[2] + 1 then
        ins_ctrl = "a"
        if delete then
            put_ctrl = "p"
        end
    end

    if not delete and #lpunct > 1 then
        move_ctrl = "h"
    end

    if not delete then
        pat = fmt([["_d%s%s%s%s%s%s%s]],
            del_ctrl, src, ins_ctrl, lpunct, rpunct, move_ctrl, put_ctrl)
    else
        pat = fmt([["_d%s%s%s]], del_ctrl, src, put_ctrl)
    end
    vim.cmd([[keepjumps normal! ]] .. pat)

    ::recover2::
    vim.fn.setreg('"', reg_old_val)
    vim.api.nvim_set_option_value("clipboard", cb_old_val, { scope = "global" })
    ::recover1::
    vim.api.nvim_win_set_cursor(0, cpos)
    if m_old_spos and m_old_epos then
        pcall(vim.api.nvim_buf_set_mark, 0, "<", m_old_spos[1], m_old_spos[2], {})
        pcall(vim.api.nvim_buf_set_mark, 0, ">", m_old_epos[1], m_old_epos[2], {})
    end
end

vim.keymap.set("n", "cs", function() surround_dc(false) end, { silent = true })
vim.keymap.set("n", "ds", function() surround_dc(true) end, { silent = true })

-- CmdAtom
local last_op
vim.api.nvim_create_autocmd('CmdAtom', {
    callback = function(ev)
        local data = ev.data
        local lhs
        if not data.changed then return end

        lhs = data.lhs
        -- undo undoLine redo
        if #lhs == 1 and string.find(lhs, "[uU]") then
            return
        end

        if (#lhs == 3 or #lhs == 4) and string.find(lhs, "^[cd]s") then
            last_op = lhs
        else
            last_op = nil
        end
    end,
})
vim.keymap.set("n", ".", function()
    if last_op then
        vim.api.nvim_feedkeys(last_op, "mt", false)
    else
        vim.api.nvim_feedkeys(".", "n", false)
    end
end)
