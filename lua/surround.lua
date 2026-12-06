local fmt = string.format
local esc = vim.keycode("<Esc>")

-- NOTE: It's a very simple implementation of cs/ds.
-- It doesn't contain any fancy feature even escape feature is not supported.
-- So "ab\"cd" will not work properly.

local surround_pairs = {
    ['"'] = { '"', '"' }, ["'"] = { "'", "'" }, ["`"] = { "`", "`" },
    ["["] = { "[", "]" }, ["]"] = { "[", "]" },
    ["{"] = { "{", "}" }, ["}"] = { "{", "}" }, ["B"] = { "{", "}" },
    ["("] = { "(", ")" }, [")"] = { "(", ")" }, ["b"] = { "(", ")" },
    ["<"] = { "<", ">" }, [">"] = { "<", ">" },
}

local find_char_loc = function(line, start, dir, fchar, pchar)
    local idx = start
    local count = 0
    local found = false

    while idx >= 1 and idx <= #line do
        local ch = line:sub(idx, idx)
        if ch == fchar then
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

local find_quote_loc = function(line, start, dir, fchar)
    local idx = start
    local count = 0
    local loc = 0

    while idx >= 1 and idx <= #line do
        local ch = line:sub(idx, idx)
        if ch == fchar then
            if count == 0 then loc = idx end
            count = count + 1
        end

        idx = idx + dir
    end

    return count % 2 == 1, loc
end

-- delete and change
local surround_dc = function(delete)
    local ok, src, dst
    local pad = ""

    ok, src = pcall(vim.fn.getcharstr)
    if not ok or src == esc then return end

    if not delete then
        ok, dst = pcall(vim.fn.getcharstr)
        if not ok or dst == esc then return end
    end

    -- surround: Invalid src or dst symbol
    if not surround_pairs[src] then return end
    if not delete then
        if not surround_pairs[dst] then return end
        if dst:match("[%)%>%}%]]") then
            pad = " "
        end

        if surround_pairs[src][1] == surround_pairs[dst][1] and pad == "" then return end
    end

    local cpos = vim.api.nvim_win_get_cursor(0)
    local cline = vim.api.nvim_get_current_line()
    -- line is too short or too long.
    if #cline <= 2 or #cline > 4096 then return end

    local srcl, srcr = surround_pairs[src][1], surround_pairs[src][2]
    local spos, epos, found
    local is_quotes = srcl:match("[\"'`]")
    local c_col = cpos[2] + 1   -- convert to 1-based index
    local cchar = cline:sub(c_col, c_col)

    if cchar == srcl and not is_quotes then
        spos = c_col
        found, epos = find_char_loc(cline, spos + 1, 1, srcr, srcl)
        if not found then return end
    elseif cchar == srcr and not is_quotes then
        epos = c_col
        found, spos = find_char_loc(cline, epos - 1, -1, srcl, srcr)
        if not found then return end
    elseif is_quotes and cchar == srcr then
        -- 1. first backward search
        epos = c_col
        found, spos = find_quote_loc(cline, epos - 1, -1, srcl)
        if not found then
            -- 2. forward search
            spos = c_col
            found, epos = find_quote_loc(cline, spos + 1, 1, srcr)
            if not found then return end
        end
    else
        found, spos = find_char_loc(cline, c_col - 1, -1, srcl, not is_quotes and srcr)
        if not found then
            found, spos = find_char_loc(cline, c_col + 1, 1, srcl, not is_quotes and srcr)
            if not found then return end
        end
        found, epos = find_char_loc(cline, spos + 1, 1, srcr, not is_quotes and srcl)
        if not found then return end
    end

    local text
    if delete then
        text = cline:sub(spos + 1, epos - 1)
    else
        local dstl, dstr = surround_pairs[dst][1], surround_pairs[dst][2]
        if cline:sub(spos + 1, spos + 1) == " " or cline:sub(epos - 1, epos - 1) == " " then
            pad = ""
        end
        text = fmt("%s%s%s%s%s", dstl, pad, cline:sub(spos + 1, epos - 1), pad, dstr)
    end

    vim.api.nvim_buf_set_text(0, cpos[1] - 1, spos - 1, cpos[1] - 1, epos, { text })
    vim.api.nvim_win_set_cursor(0, { cpos[1], spos - 1 })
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
