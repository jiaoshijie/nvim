local fmt = string.format
local esc = vim.keycode("<Esc>")

local surround_pairs = {
    ['"'] = { '"', '"' }, ["'"] = { "'", "'" }, ["`"] = { "`", "`" },
    ["["] = { "[", "]" }, ["]"] = { "[", "]" },
    ["{"] = { "{", "}" }, ["}"] = { "{", "}" }, ["B"] = { "{", "}" },
    ["("] = { "(", ")" }, [")"] = { "(", ")" }, ["b"] = { "(", ")" },
    ["<"] = { "<", ">" }, [">"] = { "<", ">" },
}
local find_bracket_loc = function(line, idx, dir, tchar, pchar)
    local count = 0
    local found = false

    while idx >= 1 and idx <= #line do
        local ch = line:sub(idx, idx)
        if ch == tchar then
            if count == 0 then
                found = true
                break
            else
                count = count - 1
            end
        end

        if ch == pchar then
            count = count + 1
        end

        idx = idx + dir
    end

    return found, idx
end

local find_bracket_pair = function(line, c_col, schar)
    local lchar, rchar = surround_pairs[schar][1], surround_pairs[schar][2]
    local cchar = line:sub(c_col, c_col)
    local found, s_col, e_col

    if cchar == lchar then
        s_col = c_col
        found, e_col = find_bracket_loc(line, s_col + 1, 1, rchar, lchar)
    elseif cchar == rchar then
        e_col = c_col
        found, s_col = find_bracket_loc(line, e_col - 1, -1, lchar, rchar)
    else
        found, s_col = find_bracket_loc(line, c_col - 1, -1, lchar, rchar)
        if not found then
            found, s_col = find_bracket_loc(line, c_col + 1, 1, lchar, rchar)
        end
        if found then
            found, e_col = find_bracket_loc(line, s_col + 1, 1, rchar, lchar)
        end
    end

    return found, s_col, e_col
end

local find_quote_pair = function(line, c_col, qchar)
    local count, idx = 0, 1
    local qe = vim.bo.quoteescape
    local found, s_col, e_col

    while idx <= #line do
        local ch = line:sub(idx, idx)
        if count % 2 == 1 and string.find(qe, ch, 1, true) then
            idx = idx + 1
            goto skip
        elseif ch ~= qchar then
            goto skip
        end

        if idx < c_col then
            s_col = idx
        elseif idx > c_col then
            if not s_col then
                s_col = idx
            else
                e_col = idx
                found = true
                break
            end
        else  -- idx == c_col
            if count % 2 == 0 then
                s_col = idx
            else
                e_col = idx
                found = true
                break
            end
        end

        count = count + 1

        ::skip::
        idx = idx + 1
    end

    return found, s_col, e_col
end

-- delete and change
local surround_dc = function(delete)
    local ok, src, dst

    ok, src = pcall(vim.fn.getcharstr)
    if not ok or src == esc then return end

    if not delete then
        ok, dst = pcall(vim.fn.getcharstr)
        if not ok or dst == esc then return end
    end

    -- surround: Invalid src or dst symbol
    if not surround_pairs[src]
        or (not delete and not surround_pairs[dst]) then
        return
    end

    local cpos = vim.api.nvim_win_get_cursor(0)
    local cline = vim.api.nvim_get_current_line()
    -- line is too short or too long.
    if #cline <= 2 or #cline > 4096 then return end

    local c_col = cpos[2] + 1
    local found, s_col, e_col
    if src:match("[\"'`]") then
        found, s_col, e_col = find_quote_pair(cline, c_col, src)
    else
        found, s_col, e_col = find_bracket_pair(cline, c_col, src)
    end
    if not found then return end

    local text = cline:sub(s_col + 1, e_col - 1)
    if not delete then
        local lch, rch, pad = surround_pairs[dst][1], surround_pairs[dst][2], ""
        if dst:match("[%)%>%}%]]") and cline:sub(s_col + 1, s_col + 1) ~= " "
            and cline:sub(e_col - 1, e_col - 1) ~= " " then
            pad = " "
        end
        text = fmt("%s%s%s%s%s", lch, pad, text, pad, rch)
    end

    vim.api.nvim_buf_set_text(0, cpos[1] - 1, s_col - 1, cpos[1] - 1, e_col, { text })
    vim.api.nvim_win_set_cursor(0, { cpos[1], s_col - 1 })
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
