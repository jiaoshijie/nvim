local _M = {}
local kit = require("kit")
local fmt = string.format

--- @class AlignSpec
--- @field delimiter string?
--- @field format string?
--- leading and trailing spaces should be trimmed inside this function
--- But the **first** field **leading** spaces should be kept, (trailing spaces also can be kept, it doesn't hurt)
--- @field split_delim_fn ?fun(line: string) : string[]
--- @field pre_align_fn ?fun(line: string) : string
--- @field post_align_fn ?fun(line: string) : string

local default_format = "l1"
local format_validate_pat = vim.regex([[\C^\%([lrc]\d\+\)\+$]])

local do_trim = function(s, do_it)
    return do_it and vim.trim(s) or s
end

--- @param line string
--- @param delim string
--- @return string[]
local split_literally = function(line, delim)
    if #line == 0 then return { "" } end

    local fields = {}
    local idx = 1

    while idx <= #line do
        local s, e = string.find(line, delim, idx, true)

        if not s then
            table.insert(fields, do_trim(line:sub(idx), idx ~= 1))
            break
        end

        table.insert(fields, do_trim(line:sub(idx, s - 1), idx ~= 1))
        table.insert(fields, line:sub(s, e))

        idx = e + 1
    end

    return fields
end

--- @param format_str string
--- @return table
local split_format_str = function(format_str)
    assert(type(format_str) == "string")

    local format = {}
    for align, pad in format_str:gmatch("([lcr])(%d+)") do
        table.insert(format, { align = align, pad = pad })
    end

    return format
end

--- @return boolean
local is_valid_range = function(slnum, elnum)
    local max_lnum = vim.api.nvim_buf_line_count(0)
    return slnum < elnum and slnum >= 1 and elnum <= max_lnum
end

--- @param s string[]
--- @return string
local find_the_longest_common_indent = function(s)
    if #s == 0 then return "" end
    if #s == 1 then return string.match(s[1], "^[ \t]*") end
    local max_n = #s[1]
    local n = 1

    while n <= max_n do
        -- \t: 9, SPACE: 32
        local byte = string.byte(s[1], n)
        if byte ~= 9 and byte ~= 32 then
            goto finished
        end

        for _, val in ipairs(s) do
            if string.byte(val, n) ~= byte then
                goto finished
            end
        end

        n = n + 1
    end

    ::finished::
    return string.sub(s[1], 1, n - 1)
end

-- NOTE: The current implementation assumes that there is no leading \t
-- character inside the string.
-- Because the position of \t may produce different view width.
--- @return string
local lcr = function(s, max_len, how, pad, last_one)
    local spaces = max_len - vim.api.nvim_strwidth(s)
    local right, left = 0, 0

    if how == "r" then
        left = spaces
    elseif how == "c" then
        right = math.floor(spaces / 2)
        left = right + (right * 2 == spaces and 0 or 1)
    else  -- how == "l"
        right = spaces
    end
    right = last_one and 0 or right
    pad = last_one and 0 or pad

    local rep = string.rep
    return fmt("%s%s%s%s", rep(" ", left), s, rep(" ", right), rep(" ", pad))
end

--- @param slnum integer  1-based
--- @param elnum integer  1-based and inclusive
--- @param force boolean
--- @param spec AlignSpec
_M.align = function(slnum, elnum, force, spec)
    if not is_valid_range(slnum, elnum) then
        kit.echo_err_msg("Align: Invalid range")
        return
    end

    if type(spec) ~= "table" then
        kit.echo_err_msg("Align: Invalid spec(AlignSpec) type")
        return
    end

    if (type(spec.delimiter) ~= "string" or #spec.delimiter == 0)
        and type(spec.split_delim_fn) ~= "function" then
        kit.echo_err_msg("Align: No delimiter or split function provided")
        return
    end

    local format_str = spec.format
    if type(format_str) ~= "string" or #format_str == 0 then
        format_str = default_format
    end

    if format_validate_pat:match_str(format_str) == nil then
        kit.echo_err_msg(fmt("Align: Invalid format: %s", format_str))
        return
    end

    local lines = vim.api.nvim_buf_get_lines(0, slnum - 1, elnum, true)
    if type(spec.pre_align_fn) == "function" then
        lines = vim.tbl_map(spec.pre_align_fn, lines)
    end

    local fields_arr
    if type(spec.split_delim_fn) == "function" then
        fields_arr = vim.tbl_map(spec.split_delim_fn, lines)
    else  -- type(spec.delimiter) == "string"
        fields_arr = vim.tbl_map(function(line)
            return split_literally(line, spec.delimiter)
        end, lines)
    end

    local first_fields = {}
    local maxes = {}
    for _, fields_line in ipairs(fields_arr) do
        if not force and #fields_line == 1 then
            goto continue
        end

        table.insert(first_fields, fields_line[1])
        fields_line[1] = vim.trim(fields_line[1])

        --- The lua language server is kind of confusing about this.
        --- @diagnostic disable-next-line: param-type-mismatch
        for idx, field in ipairs(fields_line) do
            maxes[idx] = math.max(vim.api.nvim_strwidth(field), maxes[idx] or 0)
        end
        ::continue::
    end

    local common_indent = find_the_longest_common_indent(first_fields)
    local format = split_format_str(format_str)

    for idx, fields_line in ipairs(fields_arr) do
        if not force and #fields_line == 1 then
            -- lines[idx] = fields_line[1]
            goto continue
        end

        --- @diagnostic disable-next-line: param-type-mismatch
        for sub_idx, field in ipairs(fields_line) do
            local f = format[(sub_idx - 1) % #format + 1]
            fields_line[sub_idx] = lcr(field, maxes[sub_idx], f.align, f.pad,
                sub_idx == #fields_line)
        end

        --- @diagnostic disable-next-line: param-type-mismatch
        lines[idx] = fmt("%s%s", common_indent, table.concat(fields_line, ""))
        ::continue::
    end

    if type(spec.post_align_fn) == "function" then
        lines = vim.tbl_map(spec.post_align_fn, lines)
    end

    vim.api.nvim_buf_set_lines(0, slnum - 1, elnum, true, lines)
end

return _M
