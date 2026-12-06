local kit = require("kit")
local fmt = string.format

local split_by_pipe = function(line)
    if #line == 0 then return { "" } end

    local first_s, first_e = line:find("^%s*|")
    local last_s, _ = line:find("|%s*$")

    -- Not an valid table line
    if not first_s or not last_s or first_e == last_s
        or line:sub(last_s - 1, last_s - 1) == "\\" then
        return { line }
    end

    local fields = { line:sub(1, first_e) }
    local idx = first_e + 1

    while idx <= #line do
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

local lookup_assign_op = {
    -- assign operators: = *= /= %= += -= <<= >>= &= ^= |=
    -- not assign operators <= >= == !=
    -- assign operator prefixes
    ["*"] = true, ["/"] = true, ["%"] = true, ["+"] = true, ["-"] = true,
    ["<<"] = true, [">>"] = true, ["&"] = true, ["^"] = true, ["|"] = true,
}

local split_by_assign_operators = function(line)
    if #line == 0 then return { "" } end

    -- skip the first character because leading = is absolutely not a valid assignment in C
    local s = string.find(line, "=", 2, true)
    if not s then return { line } end
    local off = 0
    local found = false

    if s < #line and line:sub(s + 1, s + 1) == "=" then
        return { line }
    end

    local pre_chars = line:sub(s - 1, s - 1)
    -- don't care other white spaces
    if pre_chars:match("[ \t_%w%)%]]") then
        found = true
    elseif lookup_assign_op[pre_chars] then
        off = 1
        found = true
    elseif s > 3 then
        pre_chars = line:sub(s - 2, s - 1)
        if lookup_assign_op[pre_chars] then
            off = 2
            found = true
        end
    end

    return not found and { line } or {
        line:sub(1, s - 1 - off),
        line:sub(s - off, s),
        vim.trim(line:sub(s + 1))
    }
end

-- starting double quote included
--- @return integer  the comma position that ends this value or the end of line position
local until_end_double_quote = function(fields, line, idx)
    local s = idx + 1
    while idx <= #line do
        s = string.find(line, '"', s, true)

        -- if s is nil, this is a wrong format. Missing the close double quote.
        if not s or s == #line then
            table.insert(fields, line:sub(idx))
            idx = #line + 1
            break
        end

        -- s < #line
        local char = line:sub(s + 1, s + 1)
        if char == '"' then
            s = s + 2
        else
            -- NOTE: Here, the returned s value should equal to s(prev s value) + 1 or nil
            -- If not, then this is a wrong format.
            -- Beacuse spaces are considered as part of csv values, they are not ignored.
            -- In this situation, simply use the next `,` as the separator.
            s = string.find(line, ',', s + 1, true)
            if not s then
                table.insert(fields, line:sub(idx))
                idx = #line + 1
                break
            end

            table.insert(fields, line:sub(idx, s - 1))
            table.insert(fields, ",")
            idx = s
            break
        end
    end

    return idx
end

local split_by_comma = function(line)
    if #line == 0 then return { "" } end

    local idx = 1
    local fields = {}

    while idx <= #line do
        local s = string.find(line, '[,"]', idx, false)

        if not s then
            table.insert(fields, line:sub(idx))
            break
        end

        local char = line:sub(s, s)
        if char == "," then
            table.insert(fields, line:sub(idx, s - 1))
            table.insert(fields, ',')
        else  -- char == '"'
            s = until_end_double_quote(fields, line, s)
        end

        idx = s + 1
    end

    return fields
end

local predefined_specs = {
    c_style_assignment = { split_delim_fn = split_by_assign_operators, format = "l1r1" },
    -- NOTE: no block/multiline comments
    c_style_trailing_line_comments = { delimiter = "//", format = "l1" },

    two_spaces = { delimiter = "  ", format = "l0" },
    spaces = { delimiter = " ", format = "l0", pre_align_fn = function(line)
        return line:gsub(" +", " ")
    end },
    multiple_spaces = { delimiter = "  ", format = "l0", pre_align_fn = function(line)
        return line:gsub("  +", "  ")
    end },

    -- Only for viewing, don't save the format csv to a file.
    comma_separated_values = { delimiter = ',', format = "r0" },
    -- NOTE: This should rarely be used. Most of the time, `:%A/,/r0` should work fine.
    comma_separated_values_advanced = { split_delim_fn = split_by_comma, format = "r0" },

    markdown_table_left = { split_delim_fn = split_by_pipe, format = "c1l1" },
    markdown_table_right = { split_delim_fn = split_by_pipe, format = "c1r1" },
    markdown_table_center = { split_delim_fn = split_by_pipe, format = "c1" },
}

--- @return AlignSpec?
local parse_args = function(args)
    args = vim.trim(args)
    if args:sub(1, 1) ~= '/' or #args == 1 then
        kit.echo_err_msg("Align: Invalid args")
        return nil
    end
    local idx = 2
    local delimiter = ""

    while idx <= #args do
        local char = args:sub(idx, idx)

        if char == '\\' then
            if idx < #args then
                idx = idx + 1
                delimiter = delimiter .. args:sub(idx, idx)
            else
                kit.echo_err_msg("Align: Stray \\ in args")
                return nil
            end
        elseif char == '/' then  -- Unescaped /
            break
        else
            delimiter = delimiter .. char
        end

        idx = idx + 1
    end

    return { delimiter = delimiter, format = args:sub(idx + 1) }
end

local complete_cb = function(arg_lead, _, _)
    return vim.tbl_map(function(item)
        return vim.startswith(item, arg_lead) and item or nil
    end, vim.tbl_keys(predefined_specs))
end

-- `\` is the escape character
-- Only `\` and `/` character need to be escaped,
-- But any other character following `\` can represet itself including `\`
-- `\/` represents `/`, `\\` represents `\`
-- A[!] /delimiter[/format]
vim.api.nvim_create_user_command("A", function(args)
    local spec

    if args.args:sub(1, 1) == '/' then
        spec = parse_args(args.args)
    else
        spec = predefined_specs[args.args]
        if not spec then
            kit.echo_err_msg(fmt("Align: Unrecognized args `%s`", args.args))
        end
    end

    if not spec then return end

    require("align.kit").align(args.line1, args.line2, args.bang, spec)
end, { bang = true, range = true, nargs = "+", complete = complete_cb })
