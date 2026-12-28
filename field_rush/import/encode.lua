-- Compact JSON for trusted, generated records. Synthetic keys are strings,
-- arrays are dense and catalog strings never need escape sequences.
local function encode(x)
  local t=type(x)
  if t=="number" then
    if x%1==0 then return tostring(x) end
    return string.format("%.17g",x)
  end
  if t=="boolean" then return tostring(x) end
  if t=="string" then
    assert(not x:find('[%c"\\]'),"Invalid catalog string")
    return '"'..x..'"'
  end
  local out={}
  if #x>0 then
    for i=1,#x do out[i]=encode(x[i]) end
    return "["..table.concat(out,",").."]"
  end
  for k,v in pairs(x) do
    assert(type(k)=="string","Non-string object key")
    out[#out+1]=encode(k)..":"..encode(v)
  end
  return "{"..table.concat(out,",").."}"
end
return encode
