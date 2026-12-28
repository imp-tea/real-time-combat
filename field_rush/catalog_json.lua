-- Reader for the builder's compact UTF-8 JSON. No whitespace or escape
-- sequences occur in these records. Find string ends in one operation,
-- since the catalog has over three million keys. Never evaluate imports.
local function parse(source)
  local byte, find, sub = string.byte, string.find, string.sub
  local pos = 1
  local function text()
    local start = pos + 1
    local stop = assert(find(source, '"', start, true), "unterminated string")
    pos = stop + 1
    return sub(source, start, stop - 1)
  end
  local function value(depth)
    if depth > 64 then error("combat data nested too deeply") end
    local ch = byte(source, pos)
    if ch == 34 then return text() end
    if ch == 123 or ch == 91 then -- object or array
      local object = ch == 123
      local closing = object and 125 or 93
      pos = pos + 1
      local result = {}
      if byte(source, pos) ~= closing then
        local index = 0
        repeat
          local key
          if object then
            assert(byte(source, pos) == 34, "expected key")
            key = text()
            assert(byte(source, pos) == 58, "expected colon")
            pos = pos + 1
          else
            index = index + 1
            key = index
          end
          result[key] = value(depth + 1)
          ch = byte(source, pos)
          if ch == closing then break end
          assert(ch == 44, "expected comma")
          pos = pos + 1
        until false
      end
      pos = pos + 1
      return result
    end
    local stop = find(source, "[,}%]]", pos) or #source + 1
    local token = sub(source, pos, stop - 1)
    pos = stop
    if token == "null" then return nil end
    if token == "true" then return true end
    if token == "false" then return false end
    return assert(tonumber(token), "expected number")
  end
  local result = value(1)
  assert(pos == #source + 1 and type(result) == "table", "invalid combat record")
  return result
end
return parse
