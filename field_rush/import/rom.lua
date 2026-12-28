-- Only the Red Rescue Team import declared in the manifest is accessible.
-- Game inputs come from the engine's active, versioned game cache.
local mod,rules = ...
local Pmd = require("src.import.pmd.PmdImport")
local fs = require("src.import.CacheFs")
local path = "data/generated/gba/pokemon/"
local chunks = {}
for i=0,3 do chunks[i+1]=assert(mod.imports:read("pmd",i*8388608,8388608)) end
local rom = table.concat(chunks)
assert(#rom==Pmd.SIZE, "Incomplete Red Rescue Team import")
local byte,word,short,uint,ptr = require("src.import.pmd.AxSprites").reader(rom)
local function stringAt(p)
  return rom:sub(p+1,assert(rom:find("\0",p+1,true))-1)
end
local function game(file)
  return assert(fs.loadActive(path..file..".lua"), "Reimport the game to restore "..file)
end
local function set(list)
  local seen={}
  for _,key in ipairs(list) do seen[key]=true end
  return seen
end

local moves,keys,normalized={},{},{}
for i=0,429 do
  local record=0x3679A0+36*i
  local name=i<413 and stringAt(ptr(record)) or rules.special[i-412]
  local action=rules.aliases[tostring(i)] or name:upper():gsub("[^A-Z0-9]+","_"):gsub("^_",""):gsub("_$","")
  local key="MOVE_"..action
  keys[i]=key
  normalized[action:gsub("_","")]=key
  local p=0xBDBC4+36*i
  local m={id=i,name=name,slots={},selector=uint(p+16),exceptions={},
           type=i<413 and rules.types[1+byte(record+6)] or "NONE"}
  for j=0,6,2 do
    local v=short(p+j)
    if v~=0 then m.slots[j]=v end
  end
  local start=uint(p+32)
  for j=start,start+uint(p+28)-1 do
    local q=0xC183C+12*j
    local species=short(q)
    m.exceptions[species]=m.exceptions[species] or short(q+2)
  end
  moves[key]=m
end
local function learnset(index)
  local learned={}
  for part=0,1 do
    local p=ptr(0x3725F8+index*8+part*4)
    while byte(p)>0 do
      local id=byte(p)
      p=p+1
      if id>=128 then id=(id-128)*128+byte(p)%128; p=p+1 end
      local key=assert(keys[id])
      local row=learned[key] or {level=0,machine=false}
      if part==1 then row.machine=true
      else
        if row.level==0 or byte(p)<row.level then row.level=byte(p) end
        p=p+1
      end
      learned[key]=row
    end
  end
  return learned
end
local version=require("src.core.GameVersion").get()
local species,forms={},{}
-- PMD stores the alternate Deoxys sprites after Unown ! and ?. Its
-- learnset is on the normal record, even when using an alternate pose.
local deoxys=({firered=417,leafgreen=418,emerald=419})[version] or 414
local names={[29]="Nidoran_F",[32]="Nidoran_M",[83]="Farfetch",[122]="MrMime"}
for i=1,416 do
  local p=Pmd.MONSTER_DATA+i*72
  local dex=word(p+60)
  if dex>=1 and dex<=386 then
    if dex==201 and i~=201 then
      forms[#forms+1]={index=i,key="unown_"..(i==415 and "emark" or i==416 and "qmark" or string.char(97+i-201))}
    elseif not species[dex] then -- use Castform's normal record
      species[dex]={index=dex==386 and deoxys or i,name=names[dex] or stringAt(ptr(p)),learned=learnset(i),teach={}}
    end
  end
end
local physical,special=set(rules.physical),set(rules.specialAttack)
local byName,categories,sketch={},{},{}
local battle,labels=game("battle_moves").moves,game("move_names")
for i=1,354 do
  local move=battle[i]
  local category=physical[i] and "physical" or special[i] and "special" or
    move.power==0 and "status" or move.type<10 and "physical" or "special"
  byName[labels[i]:gsub("[^A-Z0-9]","")]=category
  categories[i]=category
end
for _,id in ipairs(rules.sketch) do sketch[assert(normalized[labels[id]:gsub("[^A-Z0-9]","")])]=id end
local parents,national={},game("national")
local tm,evolution=game("tmhm").learnsets,game("evolutions")
-- Ruby and Sapphire have no tutor table. Emerald has extra tutor slots.
local tutor=(version~="ruby" and version~="sapphire") and game("tutor")
local tutors={}
if tutor then
  for slot,id in pairs(tutor.moves) do
    local key=normalized[labels[id]:gsub("[^A-Z0-9]","")]
    if key and (rules.tutorDonors[key] or key=="MOVE_ROCK_SLIDE") then tutors[slot]=key end
  end
end
local function has(n,i) return math.floor(n/2^i)%2==1 end
-- PMD index, National Dex number and internal GBA species are distinct.
-- In particular GBA IDs 252..276 are reserved for old Unown forms.
for dex=1,386 do
  local i=assert(national.toSpecies[dex],"Missing native species "..dex)
  local row=assert(species[dex],"Missing Rescue Team species "..dex)
  for slot,key in pairs(tutors) do
    if has(tutor.learnsets[i] or 0,slot) then row.teach[key]=true end
  end
  for j,name in pairs({[11]="TAUNT",[20]="FRUSTRATION",[29]="SHADOW_BALL"}) do
    if has(tm[i] and tm[i].lo or 0,j) then row.teach["MOVE_"..name]=true end
  end
  for _,e in ipairs(evolution[i] or {}) do
    local child=national.toNational[e.target]
    if species[child] and (child>151 or dex<=151) then parents[tostring(child)]=dex end
  end
end
if version=="firered" or version=="leafgreen" then
  for key,dex in pairs(rules.cape) do species[dex].teach[key]=true end
end
local function portrait(dex,view,form)
  local suffix=form and "_"..form or ""
  local bytes=assert(fs.readActive(path..view.."/"..national.toSpecies[dex]..suffix..".rgba"),"Reimport the game to restore portraits")
  if #bytes==16384 then return bytes end
  return love.data.decompress("string","zlib",bytes)
end
return {rom=rom,byte=byte,word=word,short=short,uint=uint,ptr=ptr,stringAt=stringAt,
  species=species,forms=forms,moves=moves,byName=byName,categories=categories,
  parents=parents,sketch=sketch,portrait=portrait,set=set}
