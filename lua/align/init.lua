local kit = require("kit")

-- TODO: add predefined patterns?

--- @return string?
--- @return string?
local split_args = function(args)
    args = vim.trim(args)
    if args:sub(1, 1) ~= '/' or #args == 1 then
        kit.echo_err_msg("Align: Invalid args")
        return nil, nil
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
                return nil, nil
            end
        elseif char == '/' then  -- Unescaped /
            break
        else
            delimiter = delimiter .. char
        end

        idx = idx + 1
    end

    return delimiter, args:sub(idx + 1)
end

-- `\` is the escape character
-- Only `\` and `/` character need to be escaped,
-- But any other character following `\` can represet itself including `\`
-- `\/` represents `/`, `\\` represents `\`
-- A[!] /delimiter[/format]
vim.api.nvim_create_user_command("A", function(args)
    local delimiter, format = split_args(args.args)
    if not delimiter then return end

    require("align.kit").align(args.line1, args.line2, args.bang, {
        delimiter = delimiter,
        format = format,
    })
end, { bang = true, range = true, nargs = "+" })
