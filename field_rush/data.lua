-- The player-built RTC file contains only JSON and PNGs. Keep it separate
-- from the mod loader, which runs Lua exclusively from the installed ZIP.
local imports, decode, verify = ...
local invalid = "Invalid combat.rtc. Rebuild it with this release and import it again."
local size = assert(imports:info("combat")).size
local function read(offset, count)
  return assert(imports:read("combat", offset, count))
end
local length = tonumber(read(0, 12):match("^RTC1(%d%d%d%d%d%d%d%d)$") or "")
assert(length and length <= 256 * 1024, invalid)
local index = decode(read(12, length))
local offset, entries = 12 + length, {}
for _, row in ipairs(index) do
  local name, count, hash = unpack(row)
  assert(type(name) == "string" and not entries[name] and type(count) == "number"
    and count > 0 and count <= 8 * 1024 * 1024 and count % 1 == 0
    and type(hash) == "string" and #hash == 64, invalid)
  entries[name] = {offset = offset, count = count, hash = hash}
  offset = offset + count
end
assert(offset == size and entries.library and entries["assets/body/001.png"], invalid)

local Data = {}
function Data:read(name)
  local entry = assert(entries[name], invalid)
  local bytes = read(entry.offset, entry.count)
  assert(verify(bytes, entry.hash), invalid)
  return bytes
end

function Data:image(path)
  local bytes
  if path == "assets/shiny-stars.png" then
    bytes = require("src.import.CacheFs").readActive("data/generated/gba/pokemon/battle_anims/tags/GOLD_STARS.png")
  else
    bytes = self:read(path)
  end
  return love.graphics.newImage(love.filesystem.newFileData(assert(bytes), path))
end

function Data.library()
  local lib = decode(Data:read("library"))
  local moves, bodies = 0, 0
  local groups = {moves=true, bodies=true, effects=true, fieldMoves=true}
  for i, group in ipairs(lib.parts) do
    assert(groups[group], invalid)
    local rows = decode(Data:read(tostring(i)))
    for key, value in pairs(rows) do
      assert(not lib[group][key], invalid)
      lib[group][key] = value
      if group == "moves" then moves = moves + 1 end
      if group == "bodies" then bodies = bodies + 1 end
    end
  end
  assert(moves == 9716 and bodies == 251, invalid)
  return lib
end
return Data
