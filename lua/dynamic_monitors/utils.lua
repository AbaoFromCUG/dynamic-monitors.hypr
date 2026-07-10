local M = {}

--- @param msg string
function M.hello(msg)
    return "Hello from " .. msg .. "!"
end

--- @param dst table
--- @param src table
function M.deep_extend(dst, src)
    for k, v in pairs(src) do
        if type(v) == "table"
            and type(dst[k]) == "table"
        then
            M.deep_extend(dst[k], v)
        else
            dst[k] = v
        end
    end
    return dst
end

function M.inspect(value, indent)
    if type(value) ~= "table" then
        return tostring(value)
    end

    local function format_key(k)
        if type(k) == "string" and k:match("^[%a_][%w_]*$") then
            return k
        end
        return "[" .. M.inspect(k) .. "]"
    end

    indent = indent or ""
    local next_indent = indent .. "  "
    local lines = { "{" }
    local entries = {}

    for k, v in pairs(value) do
        table.insert(
            entries,
            string.format(
                "%s%s = %s",
                next_indent,
                format_key(k),
                M.inspect(v, next_indent)
            )
        )
    end

    for i, entry in ipairs(entries) do
        if i < #entries then
            entry = entry .. ","
        end
        table.insert(lines, entry)
    end

    table.insert(lines, indent .. "}")
    return table.concat(lines, "\n")
end

return M
